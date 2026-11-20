{ lib, ... }:
{

 users.users.unix.openssh.authorizedKeys.keys = [
    "sk-ecdsa-sha2-nistp256@openssh.com AAAAInNrLWVjZHNhLXNoYTItbmlzdHAyNTZAb3BlbnNzaC5jb20AAAAIbmlzdHAyNTYAAABBBK8pN7zB4m+84i79/bnErlGKQWreOkVxLjXAepPxKKNOWEqdEYDjGVeWIAfEl6nTFAw33Zs7lR/Us4E1ao33JuwAAAAEc3NoOg== ssh:"
  ];
  services.openssh.settings = {
    PermitRootLogin = lib.mkForce "no";
    PasswordAuthentication = lib.mkForce false;
    KbdInteractiveAuthentication = lib.mkForce false;
    PubkeyAuthentication = lib.mkForce true;
  };

  boot.loader.timeout = lib.mkForce 2;
}
