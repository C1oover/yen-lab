{ inputs, pkgs, guest }:
let
  offline = guest.extendModules {
    modules = [
      ({ lib, config, ... }: {
        microvm.interfaces = lib.mkForce [];
        boot.kernelParams = [ "systemd.show_status=yes" ];
        systemd = {
          sysusers.enable = true;
          services = {
            systemd-networkd-wait-online.enable = false;
            awl.wantedBy = lib.mkForce [];
            agenix-install-secrets = {
              unitConfig.RequiresMountsFor = "/persist";
              preStart = ''
                ${import ./test-enroll.nix {
                  inherit inputs pkgs;
                  name = "home-assistant";
                  root = "/persist/enrollment";
                  awl = config.services.awl.package;
                }}
              '';
            };
            smoke = {
              wantedBy = [ "multi-user.target" ];
              after = [ "agenix-chown.service" "home-assistant.service" ];
              serviceConfig = { Type = "oneshot"; StandardOutput = "journal+console"; StandardError = "journal+console"; };
              path = [ pkgs.curl pkgs.jq pkgs.util-linux pkgs.diffutils ];
              script = ''
                set -eu
                mountpoint /var/lib/hass
                mountpoint /persist
                test "$(stat -Lc %a /run/agenix/awl)" = 400
                jq -er .peerId /run/agenix/awl | cmp - /persist/enrollment/pins/home-assistant
                curl -sSf --retry 40 --retry-connrefused --retry-delay 1 http://127.0.0.1:8123/ -o /dev/null
                if test -f /var/lib/hass/initial-pin; then
                  cmp /var/lib/hass/initial-pin /persist/enrollment/pins/home-assistant
                  echo YEN-COLD-OK >/dev/console
                else
                  cp /persist/enrollment/pins/home-assistant /var/lib/hass/initial-pin
                  echo YEN-FIRST-OK >/dev/console
                fi
                systemctl poweroff --no-block
              '';
            };
          };
        };
      })
    ];
  };
in pkgs.runCommand "yen-appliance-cold-boot" {
  requiredSystemFeatures = [ "kvm" ];
} ''
  set -e
  for stage in FIRST COLD; do
    timeout 110 ${offline.config.microvm.declaredRunner}/bin/microvm-run >boot.log 2>&1 || {
      tr '\r' '\n' <boot.log | grep -Ea 'Failed|Error|panic|timed out|mount|could not|qemu-system|FAILED|smoke|agenix|curl:|cmp:|not found|[Y]EN-' | tail -25
      exit 1
    }
    grep -a "YEN-$stage-OK" boot.log >> "$out"
  done
''
