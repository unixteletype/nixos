{ ... }: {
  security.sudo.extraRules = [
    {
      users = [ "unix" ];
      runAs = "ALL:ALL";
      commands = [
        {
          command = "ALL";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];

  services.openssh.enable = true;
  services.openssh.openFirewall = true;
  services.openssh.settings.X11Forwarding = true;

  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
  };

  networking.nftables.enable = true;

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [  ];

    interfaces.wlo1.allowedTCPPorts = [
      53
    ];

    interfaces.wlo1.allowedUDPPorts = [
      53
      67
    ];
  };
}
