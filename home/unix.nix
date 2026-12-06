{ pkgs, ... }:

{
  imports = [ ./config-sync.nix ];

  home.username = "unix";
  home.homeDirectory = "/home/unix";
  home.stateVersion = "26.05";

  programs.home-manager.enable = true;

  home.packages = with pkgs; [
    tree
  ];
}
