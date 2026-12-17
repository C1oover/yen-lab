{ pkgs, ... }: {
  zramSwap.enable = true;
  hardware.cpu.intel.updateMicrocode = true;
  boot = {
    kernelPackages = pkgs.linuxPackages;
    kernelPatches = [
      { name = "matebook-e-dsi-gpio"; patch = ./0001.patch; }
      { name = "matebook-e-dsi-dsb"; patch = ./0002.patch; }
    ];
    kernelParams = [ "intel_idle.max_cstate=2" ];
  };
}
