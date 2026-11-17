{ pkgs, ... }: {
  musnix = {
    enable = true;
    rtcqs.enable = true;

    kernel = {
      realtime = true;
      packages = pkgs.linuxPackages_latest;
    };
  };

  services.pipewire = {
    enable = true;
    pulse.enable = true;
  };
}
