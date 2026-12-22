{ pkgs }:
pkgs.testers.runNixOSTest {
  name = "delivery-recovery";
  nodes.machine = { pkgs, ... }: {
    system.switch.enable = true;
    nix.enable = true;
    virtualisation.memorySize = 2048;
    specialisation.trial.configuration.environment.etc."trial".text = "candidate";
    environment.systemPackages = [
      (pkgs.writeShellScriptBin "activate-test" (builtins.readFile ../automation/activate))
      (pkgs.writeShellScriptBin "probe" ''
        if test -e /etc/trial; then
          touch /run/saw-trial
          touch /var/lib/nixos/delivery/paused
          exit 1
        fi
      '')
    ];
  };
  testScript = ''
    machine.start()
    machine.wait_for_unit("multi-user.target")
    old = machine.succeed("readlink -f /run/current-system").strip()
    machine.succeed(f"nix-env -p /nix/var/nix/profiles/system --set {old}")
    cmd = f"activate-test {old}/specialisation/trial {'1'*40} $(command -v probe)"
    machine.fail(cmd)
    machine.succeed("test -e /run/saw-trial && test ! -e /etc/trial && test -e /var/lib/nixos/delivery/recovered")
    machine.succeed(f"test $(readlink -f /run/current-system) = {old}")
    machine.succeed(f"test $(readlink -f /nix/var/nix/profiles/system) = {old}")
  '';
}
