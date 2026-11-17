{ ... }: {
  networking.hostName = "nixos";
  networking.networkmanager.enable = true;

  networking.networkmanager.ensureProfiles = {
    environmentFiles = [
      "/run/secrets/hotspot-env"
    ];

    profiles.MacHotspot = {
      connection = {
        id = "MacHotspot";
        type = "wifi";
        interface-name = "wlo1";
        autoconnect = true;
      };

      wifi = {
        mode = "ap";
        ssid = "NixOS-Mac";
        band = "bg";
      };

      wifi-security = {
        key-mgmt = "wpa-psk";
        psk = "$HOTSPOT_PASSWORD";
      };

      ipv4.method = "shared";
      ipv6.method = "disabled";
    };
  };
}
