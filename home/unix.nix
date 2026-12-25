{ pkgs, ... }:

{
  imports = [ ./unix/default.nix ];

  home.username = "unix";
  home.homeDirectory = "/home/unix";
  home.stateVersion = "26.05";

  programs.home-manager.enable = true;

  home.packages = [ (pkgs.python314.withPackages (ps: [ ps.pip ])) ];
}
