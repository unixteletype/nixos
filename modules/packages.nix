{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    vim
    wget
    git
    curl
    btrfs-progs
    cryptsetup
    ardour
    alsa-utils
  ];

  programs.mtr.enable = true;
  nixpkgs.config.allowUnfree = true;
}
