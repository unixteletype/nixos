{ pkgs, inputs, ... }: let
  pin = builtins.fromJSON (builtins.readFile ./codex-linux.json);
  codexUpstream = pkgs.stdenvNoCC.mkDerivation {
    pname = "codex";
    inherit (pin) version;
    src = pkgs.fetchurl {
      url = "https://github.com/${pin.repo}/releases/download/${pin.prefix}${pin.version}/${pin.asset}";
      inherit (pin) sha256;
    };
    dontUnpack = true;
    dontStrip = true;
    dontPatchELF = true;
    installPhase = ''
      runHook preInstall
      mkdir -p "$out/bin"
      tar -xOzf "$src" codex-x86_64-unknown-linux-musl > "$out/bin/codex"
      chmod 755 "$out/bin/codex"
      runHook postInstall
    '';
    doInstallCheck = true;
    installCheckPhase = ''
      export HOME="$TMPDIR"
      test "$("$out/bin/codex" --version)" = "codex-cli ${pin.version}"
    '';
    meta.platforms = [ "x86_64-linux" ];
    meta.mainProgram = "codex";
  };
  bubblewrapUpstream = pkgs.bubblewrap.overrideAttrs (_: {
    src = inputs.bubblewrap-src;
    version = builtins.substring 1 100
      (builtins.fromJSON (builtins.readFile ../flake.lock))
        .nodes.bubblewrap-src.original.ref;
  });
in {
  programs.firefox.enable = true;
  environment.systemPackages = with pkgs; [
    (pkgs.callPackage ./display/terminal.nix { })
    papirus-icon-theme
    brightnessctl
    playerctl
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
    codexUpstream
    ripgrep
    bubblewrapUpstream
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
