{ lib, ... }: {
  hardware.graphics.enable = true;

  services.xserver.videoDrivers =
    lib.mkForce [ "amdgpu" "nvidia" ];

  hardware.nvidia = {
    open = true;

    modesetting.enable = true;

    prime = {
      amdgpuBusId = "PCI:6@0:0:0";
      nvidiaBusId = "PCI:1@0:0:0";

      offload = {
        enable = true;
        enableOffloadCmd = true;
      };
    };
  };
}
