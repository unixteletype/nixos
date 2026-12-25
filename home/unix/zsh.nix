{ config, lib, pkgs, ... }:
let
  mac = pkgs.stdenv.hostPlatform.isDarwin;
  # Preserve project environments and the NixOS privileged wrapper directory.
  preferProfiles = ''
    typeset -U path
    if [[ -z ''${IN_NIX_SHELL-} && -z ''${VIRTUAL_ENV-} && -z ''${CONDA_PREFIX-} ]]; then
      path=(${lib.optionalString (!mac) "/run/wrappers/bin"}
        /etc/profiles/per-user/${config.home.username}/bin
        /run/current-system/sw/bin /nix/var/nix/profiles/default/bin "$path[@]")
    fi
  '';
in {
  programs.zsh = {
    enable = true;
    dotDir = config.home.homeDirectory;
    enableCompletion = !mac; # nix-darwin already runs compinit.
    defaultKeymap = "viins";
    history = {
      path = "${config.home.homeDirectory}/.histfile";
      size = 1000;
      save = 1000;
      share = false;
    };
    shellAliases = {
      python = "python3";
      pip = "python3 -m pip";
      nixos = "ssh nixos";
      unix = "ssh unix";
    } // lib.optionalAttrs mac { ssh = "TERM=xterm-256color ssh"; };
    envExtra = lib.mkIf mac ''
      if [[ -r "$HOME/.config/zsh/private.env" ]]; then
        source "$HOME/.config/zsh/private.env"
      fi
    '';
    profileExtra = preferProfiles;
    initContent = lib.mkAfter (preferProfiles + ''
      setopt autocd beep nomatch notify
      unsetopt extendedglob
      PROMPT='$ '
    '' + lib.optionalString mac ''
      # Compatibility paths stay behind Nix while legacy applications migrate.
      path+=("$HOME/local-stack/bin" "$HOME/.local/bin" "$HOME/.elan/bin"
        "$HOME/.cargo/bin" /opt/homebrew/bin /opt/homebrew/sbin
        /Applications/calibre.app/Contents/MacOS
        "$HOME/Library/Application Support/JetBrains/Toolbox/scripts")
    '');
  };
}
