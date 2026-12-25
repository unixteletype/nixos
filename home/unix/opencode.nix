{ pkgs, ... }:
let ai = import ../../packages/ai { p = pkgs; };
in {
  home.packages = if pkgs.stdenv.hostPlatform.isDarwin then [ ai.opencode ai.ask ai.webui ] else [ pkgs.opencode ];
}
