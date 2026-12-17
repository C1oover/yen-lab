# Hardware-only profile. The lab must never apply the tuned clocks.
{ pkgs, ... }: {
  swapDevices = [{
    device = "/dev/disk/by-partuuid/00000000-0000-4000-8000-0000000000ab";
    randomEncryption.enable = true;
  }];
  boot.kernelParams = [ "zswap.enabled=1" "zswap.compressor=zstd" "zswap.zpool=zsmalloc" ];
  systemd.oomd.enable = true;
  services.lact.enable = true;
  systemd.services.lactd = {
    environment.LACT_DAEMON_CONFIG_DIR = "/persist/lact";
    preStart = ''
      install -d -m0700 /persist/lact
      if ! test -e /persist/lact/config.yaml; then
        install -m0600 ${pkgs.writeText "lact-seed" ''
          version: 5
          daemon:
            log_level: info
            admin_group: wheel
            disable_clocks_cleanup: false
          apply_settings_timer: 5
          gpus:
            10DE:2204-1462:3884-0000:01:00.0:
              fan_control_enabled: false
              power_cap: 270.0
              min_core_clock: 210
              max_core_clock: 1875
              gpu_clock_offsets:
                0: 200
              mem_clock_offsets:
                0: 1700
          current_profile: null
          auto_switch_profiles: false
        ''} /persist/lact/config.yaml
      fi
    '';
  };
}
