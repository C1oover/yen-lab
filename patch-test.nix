{ pkgs }:
pkgs.runCommand "artemis-dsi-check" {
  nativeBuildInputs = [ pkgs.gnutar pkgs.xz pkgs.gzip pkgs.patch ];
} ''
  tar -xf ${pkgs.linuxPackages.kernel.src} --strip-components=1 --wildcards \
    '*/drivers/gpu/drm/i915/display/intel_dsi_vbt.c' \
    '*/drivers/gpu/drm/i915/display/intel_display.c'
  patch -p1 --fuzz=0 < ${./hardware/0001.patch}
  patch -p1 --fuzz=0 < ${./hardware/0002.patch}
  touch "$out"
''
