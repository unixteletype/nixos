import Foundation
import CryptoKit
import LocalAuthentication
import Security

typealias Key = SecureEnclave.P256.KeyAgreement.PrivateKey
let base = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".victus-unlock")
let file = base.appendingPathComponent("sealed.json")
let target = "192.168.1.75"
let context = LAContext()
context.localizedReason = "Unlock the encrypted NixOS disk on Victus"
context.localizedFallbackTitle = ""
context.touchIDAuthenticationAllowableReuseDuration = 0
umask(0o077)
signal(SIGPIPE, SIG_IGN)
func require(_ ok: Bool, _ message: String) {
    if !ok { print(message); exit(1) }
}
struct Envelope: Codable {
    let enclave, peer, box: Data
    static func derive(_ secret: SharedSecret) -> SymmetricKey {
        secret.hkdfDerivedSymmetricKey(using: SHA256.self, salt: Data("Victus v1".utf8),
            sharedInfo: Data("cryptroot".utf8), outputByteCount: 32)
    }
    init(_ data: Data) throws {
        var error: Unmanaged<CFError>?
        guard let acl = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            [.privateKeyUsage, .biometryCurrentSet], &error) else { throw error!.takeRetainedValue() }
        let key = try Key(accessControl: acl)
        let sender = P256.KeyAgreement.PrivateKey()
        enclave = key.dataRepresentation
        peer = sender.publicKey.rawRepresentation
        let secret = try sender.sharedSecretFromKeyAgreement(with: key.publicKey)
        box = try AES.GCM.seal(data, using: Self.derive(secret)).combined!
    }
    func open() throws -> Data {
        let key = try Key(dataRepresentation: enclave, authenticationContext: context)
        let secret = try key.sharedSecretFromKeyAgreement(with: P256.KeyAgreement.PublicKey(rawRepresentation: peer))
        return try AES.GCM.open(AES.GCM.SealedBox(combined: box), using: Self.derive(secret))
    }
}
func send(_ args: [String], ready: Bool, data: () throws -> Data) throws {
    let ssh = Process(), input = Pipe(), output = Pipe()
    ssh.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
    ssh.arguments = ["-T","-oBatchMode=yes","-oStrictHostKeyChecking=yes","-oConnectTimeout=6"] + args
    ssh.standardInput = input
    ssh.standardOutput = output
    try ssh.run()
    defer { if ssh.isRunning { ssh.terminate() } }
    if ready {
        let marker = try output.fileHandleForReading.read(upToCount: 6)
        require(marker == Data("READY\n".utf8), "No verified disk prompt. Nothing sent.")
    }
    try input.fileHandleForWriting.write(contentsOf: data())
    try input.fileHandleForWriting.close()
    ssh.waitUntilExit()
    require(ssh.terminationStatus == 0, "SSH or disk check failed.")
}
func verify(_ data: Data) throws {
    try send(["nixos","sudo -n cryptsetup open --test-passphrase --key-file=- /dev/disk/by-uuid/c80e5409-033d-4dee-be72-c7a3b6ada70d"],ready:false) { data }
}
func run() throws {
    let mode = CommandLine.arguments.dropFirst().first ?? "unlock"
    let vm = mode == "vm-test"
    if !vm {
        require(SecureEnclave.isAvailable && context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error:nil)
            && context.biometryType == .touchID, "Touch ID unavailable.")
    }
    switch mode {
    case "probe":
        _ = try Envelope(Data("probe".utf8))
        print("Touch ID available. Secure Enclave key creation passed.")
    case "setup":
        require(!FileManager.default.fileExists(atPath:file.path), "Already enrolled. Run check.")
        var buffer = [CChar](repeating:0,count:4096)
        guard readpassphrase("Victus LUKS passphrase (one time): ", &buffer, buffer.count, RPP_REQUIRE_TTY) != nil else { exit(1) }
        let secret = buffer.withUnsafeBytes { Data($0.prefix(while: { $0 != 0 })) }
        _ = buffer.withUnsafeMutableBytes { memset_s($0.baseAddress!, $0.count, 0, $0.count) }
        require(!secret.isEmpty && secret.count < 4095, "Invalid length.")
        try verify(secret)
        let envelope = try Envelope(secret)
        let recovered = try envelope.open()
        require(recovered == secret, "Touch ID check failed.")
        try JSONEncoder().encode(envelope).write(to:file,options:.withoutOverwriting)
        print("Enrollment and disk check passed.")
    case "check":
        try verify(JSONDecoder().decode(Envelope.self,from:Data(contentsOf:file)).open())
        print("Touch ID and live disk check passed.")
    case "unlock","vm-test":
        try send(["-F","/dev/null","-oIdentitiesOnly=yes","-oIdentityAgent=none","-i",base.path+"/client",
          "-oGlobalKnownHostsFile=/dev/null","-oUserKnownHostsFile="+base.path+(vm ? "/vm_hosts" : "/known_hosts"),
          "-oHostKeyAlias="+(vm ? "victus-vm":"victus-preboot"),"-p",vm ? "32222":"2222",
          vm ? "root@127.0.0.1":"root@"+target],ready:true) {
            if vm { return Data("vm-test-only".utf8) }
            return try JSONDecoder().decode(Envelope.self,from:Data(contentsOf:file)).open()
        }
        print("Reply delivered. Verify boot separately.")
    default: print("Usage: victus-unlock [setup|check|unlock]"); exit(2)
    }
}
do { try run() } catch { print("Stopped:",error.localizedDescription); exit(1) }
