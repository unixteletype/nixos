{ pkgs, lib, ... }:
let ai = import ../../packages/ai { p = pkgs; };
in {
  home.file.".local/share/nix-envs/ai" = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    source = ai.core;
  };
  home.packages = if pkgs.stdenv.hostPlatform.isDarwin then [ ai.opencode ai.ask ai.webui ] else [ pkgs.opencode ];
}
