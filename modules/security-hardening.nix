{ ... }:
{
  # Keep existing keys, SFTP, forwarding, hotspot routing and audio behavior.
  services.openssh.settings = {
    AllowUsers = [ "unix" ];
    LoginGraceTime = 30;
    MaxAuthTries = 3;
    MaxStartups = "10:30:30";
    PermitEmptyPasswords = false;
  };

  boot.kernel.sysctl = {
    # Restrict kernel address disclosure and privileged temporary-file attacks.
    "kernel.kptr_restrict" = 2;
    "fs.protected_fifos" = 2;
    "fs.protected_regular" = 2;

    # Ignore unsolicited route redirects; do not change IP forwarding/NAT.
    "net.ipv4.conf.all.accept_redirects" = 0;
    "net.ipv4.conf.default.accept_redirects" = 0;
    "net.ipv4.conf.all.secure_redirects" = 0;
    "net.ipv4.conf.default.secure_redirects" = 0;
    "net.ipv4.conf.all.send_redirects" = 0;
    "net.ipv4.conf.default.send_redirects" = 0;
    "net.ipv6.conf.all.accept_redirects" = 0;
    "net.ipv6.conf.default.accept_redirects" = 0;
  };
}
