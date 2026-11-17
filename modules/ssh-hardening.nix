{ lib, ... }:
{
  services.openssh.settings = {
    PermitRootLogin = lib.mkForce "no";
    PasswordAuthentication = lib.mkForce false;
    KbdInteractiveAuthentication = lib.mkForce false;
    PubkeyAuthentication = lib.mkForce true;
  };

  boot.loader.timeout = lib.mkForce 2;
}
