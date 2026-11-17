{ ... }: {
  services.openssh.enable = true;

  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
  };

  networking.nftables.enable = true;

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ 22 ];

    interfaces.wlo1.allowedTCPPorts = [
      53
    ];

    interfaces.wlo1.allowedUDPPorts = [
      53
      67
    ];
  };
}
