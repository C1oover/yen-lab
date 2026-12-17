{ resources, node }:
{ config, lib, pkgs, ... }:
let
  backing = "/persist/live";
  projection = resources.lib.preservation { inherit node backing; users = config.users.users; };
  inherit (projection) rows;
  inherit (resources.lib) experimental;
  exports = map (job: experimental.restic {
    inherit job rows;
    external.cloud.host = "backup.example.invalid";
  }) node.backups;
in {
  imports = [
    (resources.lib.bcachefs {
      rows = [];
      mount = "/persist";
      snapshot = { source = backing; directory = "/persist/snapshots"; };
    })
  ];
  config = lib.mkMerge [
    {
      inherit (projection) preservation;
      # Use the running generation's service before replacing it. Skip dry runs
      # and first installation into an offline root without a running system.
      system.preSwitchChecks.history = ''
        case "$2" in
          switch|boot|test)
            if [[ -e /run/current-system ]]; then
              ${pkgs.systemd}/bin/systemctl start yen-snapshot.service
            fi
            ;;
        esac
      '';
      systemd = {
        tmpfiles.rules = [ "d /persist/snapshots 0700 root root -" ];
        timers.yen-snapshot = {
          wantedBy = [ "timers.target" ];
          timerConfig = { OnCalendar = "daily"; Persistent = true; };
        };
      };
    }
    (import ./sync.nix { inherit resources node rows; } { inherit pkgs lib; })
    (lib.mkIf (exports != []) {
      assertions = [{
        assertion = builtins.length (lib.unique (map (e: e.repository) exports)) == 1;
        message = "Each distinct history repository needs its own credential set.";
      }];
      services.restic.backups.history = {
        paths = map (e: e.path) exports;
        inherit (builtins.head exports) repository;
        passwordFile = "/persist/enrollment/history/password";
        environmentFile = "/persist/enrollment/history/environment";
        initialize = false;
        timerConfig = { OnCalendar = "03:30"; Persistent = true; };
      };
      systemd.services.restic-backups-history = {
        requires = [ "postgresqlBackup-immich.service" ];
        after = [ "postgresqlBackup-immich.service" ];
      };
    })
  ];
}
