{ ... }: {
  # Keep Ardour's launcher and desktop entry, with JACK scoped to Ardour.
  nixpkgs.overlays = [ (_final: prev: {
    ardour = prev.symlinkJoin {
      name = "ardour-pipewire-${prev.ardour.version}";
      paths = [ prev.ardour ];
      nativeBuildInputs = [ prev.makeWrapper ];
      postBuild = ''
        rm "$out/bin/ardour9"
        makeWrapper ${prev.pipewire.jack}/bin/pw-jack "$out/bin/ardour9" \
          --add-flags ${prev.ardour}/bin/ardour9
      '';
    };
  }) ];
}
