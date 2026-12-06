{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    vim
    wget
    git
    curl
    btrfs-progs
    cryptsetup
    ardour
    neural-amp-modeler-lv2
    gxplugins-lv2
    chow-centaur
    dragonfly-reverb
    alsa-utils
    codex
    easyeffects
    pavucontrol
  ];

  programs.nh = {
    enable = true;
    flake = "/home/unix/nixos";
  };

  programs.mtr.enable = true;
  nixpkgs.config.allowUnfree = true;
}
