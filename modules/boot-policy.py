"""Authorize the next Victus boot using the measured HP firmware prefix."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys

STATE = Path("/persist/private/victus-policy")
DISK = "/dev/disk/by-uuid/c80e5409-033d-4dee-be72-c7a3b6ada70d"


def check(condition, message):
    if not condition:
        raise RuntimeError(message)


def sha256(record):
    return bytes.fromhex(next(d["digest"] for d in record["digests"] if d["hashAlg"] == "sha256"))


def extend(events):
    value = bytes(32)
    for digest in events:
        check(len(digest) == 32, "wrong TPM bank")
        value = hashlib.sha256(value + digest).digest()
    return value.hex()


def pe(tool, image):
    result = subprocess.check_output([tool, "lock-pe", "--pcrlock=-", image])
    record, = json.loads(result)["records"]
    check(record["pcr"] == 4, "unexpected EFI measurement")
    return sha256(record)


def reference(profile):
    log = json.loads((STATE / (profile + ".json")).read_text())
    events = {}
    for number in (4, 7, 9, 12):
        entries = [sha256(r) for r in log if r["pcr"] == number]
        expected = (STATE / f"{profile}.{number}").read_text().strip().lower()
        check(extend(entries) == expected, f"{profile} PCR {number} baseline mismatch")
        events[number] = entries
    check(len(events[4]) in (5, 6), "unexpected firmware boot chain")
    return events


def predict(tool, profile, loader, kernel, initrd=None, cmdline=None):
    events = reference(profile)
    # Firmware measures the loader and its EFI payload after three fixed events.
    chain = events[4][:3] + [pe(tool, loader), pe(tool, kernel)]
    pcr = {4: extend(chain), 7: extend(events[7])}
    if profile == "gaming":
        # systemd-boot supplies the initrd path before the entry's options.
        line = "initrd=\\EFI\\Fortnite\\initrd " + cmdline.strip()
        cmd = hashlib.sha256((line + "\0").encode("utf-16le")).digest()
        with initrd.open("rb") as stream:
            ram = hashlib.file_digest(stream, "sha256").digest()
        pcr.update({9: extend([cmd, ram]), 12: extend([cmd])})
    else:
        # The complete signed UKI, including initrd and command line, is in PCR 4.
        # No external command-line addons are allowed on this entry.
        pcr[12] = extend([])
    return "+".join(f"{n}:sha256={value}" for n, value in sorted(pcr.items()))


def tokens(disk):
    raw = subprocess.check_output(["cryptsetup", "luksDump", "--dump-json-metadata", disk])
    return json.loads(raw)["tokens"]


def running_policy(policy, bank=Path("/sys/class/tpm/tpm0/pcr-sha256")):
    # Read every register before deciding. Missing measurements must stop rotation.
    matches = []
    for entry in policy.split("+"):
        index, digest = entry.split(":sha256=")
        check(index in {"4", "7", "9", "12"}, "unexpected PCR")
        current = (bank / index).read_text().strip().lower()
        check(len(bytes.fromhex(current)) == 32, "invalid live PCR")
        matches.append(current == digest)
    return all(matches)


def rotation_candidate(history):
    # Keep the latest image for rollback and the running image for further
    # unattended enrollments. This can temporarily require a third slot.
    for saved in history[:-1]:
        if not running_policy(saved["policy"]):
            return saved
    return None


def enroll(profile, policy, disk=DISK, state=STATE):
    marker = state / (profile + ".managed")
    before = tokens(disk)
    args = ["systemd-cryptenroll", "--unlock-tpm2-device=auto",
            "--tpm2-device=auto", "--tpm2-pcrs=" + policy]
    history = json.loads(marker.read_text()) if marker.exists() else []
    for saved in history:
        old = before.get(saved["id"])
        check(old and old["type"] == "systemd-tpm2" and
              old["tpm2-policy-hash"] == saved["hash"] and
              old["keyslots"] == [saved["slot"]], "managed token changed outside installer")
        if policy == saved["policy"]:
            return
        # Only rotate a slot this installer created. Never select all TPM slots.
        check(int(saved["slot"]) >= 3, "reserved recovery slot")
    candidate = rotation_candidate(history)
    if candidate:
        args.append("--wipe-slot=" + candidate["slot"])
        history.remove(candidate)
    subprocess.run(args + [disk], check=True, timeout=90)
    after = tokens(disk)
    added = [(i, t) for i, t in after.items() if before.get(i) != t and t["type"] == "systemd-tpm2"]
    if not added:
        # An existing enrollment already covers this image. Do not claim it.
        check(before == after, "unexpected token changes")
        return
    (identifier, token), = added
    slot, = token["keyslots"]
    check(int(slot) >= 3, "unexpected enrollment slot")
    temp = marker.with_suffix(".new")
    history.append(dict(id=identifier, slot=slot, policy=policy, hash=token["tpm2-policy-hash"]))
    temp.write_text(json.dumps(history))
    temp.replace(marker)


if __name__ == "__main__":
    tool, directory, mode = sys.argv[1:]
    root = Path(directory)
    regular = predict(tool, "regular", root/"loader.efi", root/"current.efi")
    gaming = predict(tool, "gaming", root/"bootx64.efi", root/"linux.efi",
                     root/"gaming-initrd", (root/"options").read_text())
    if mode == "check":
        print("Validated both measurement plans")
        sys.exit(0)
    check(mode == "enroll", "invalid mode")
    enroll("regular", regular)
    enroll("gaming", gaming)
