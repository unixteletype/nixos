{ pkgs, ... }:
let
  server = pkgs.writeShellScript "victus-xserver" (builtins.readFile ./server.sh);
  client = pkgs.writeShellScript "victus-session" (builtins.readFile ./client.sh);
in
{
  environment.etc."victus/layout.conf".source = ./layout.conf;
  environment.loginShellInit = ''
    if [ -z "$DISPLAY" ] && [ "$(tty)" = /dev/tty1 ] && [ "$(id -un)" = unix ]; then
      export XSERVERRC=${server} XINITRC=${client}
      exec startx
    fi
  '';
}
