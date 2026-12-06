
{ pkgs, ... }: {
  imports = [ ./audio-jack-wrapper.nix ];
  musnix = {
    enable = true;
    rtcqs.enable = true;

    kernel = {
      realtime = true;
      packages = pkgs.linuxPackages_latest;
    };
  };
environment.systemPackages = with pkgs; [
  ardour
  guitarix
  gxplugins-lv2
  neural-amp-modeler-lv2
  chow-centaur
  lsp-plugins
  x42-plugins
  dragonfly-reverb
  calf
  zam-plugins
  distrho-ports
  pipewire.jack
  qpwgraph
];
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;

    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;

    extraConfig.pipewire."92-studio" = {
      "context.properties" = {
        "default.clock.rate" = 192000;
        "default.clock.quantum" = 128;
        "default.clock.min-quantum" = 128;
        "default.clock.max-quantum" = 2048;
      };
    };
  };
}

