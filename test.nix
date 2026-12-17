{ pkgs, plan, modules }:
let
  node = plan.nodes.desk;
  share = builtins.head node.sync;
  job = builtins.head node.backups;
in
assert builtins.attrNames plan.nodes == [ "desk" ] && node.root == "reset";
assert share.peers == [ { node = "mobile"; mode = "ro"; } ];
assert (builtins.head plan.external.mobile.sync).mode == "ro";
assert builtins.length node.backups == 1 && job.stateId == share.stateId;
assert job.destination.id == "archive" && job.status == "planned";
pkgs.testers.runNixOSTest {
  name = "workspace";
  nodes = {
    desk = {
      imports = modules;
      environment.systemPackages = with pkgs; [
        syncthing apacheHttpd jq openssl restic
        (writeShellApplication {
          name = "history-repo";
          text = ''
            export RESTIC_REST_USERNAME=writer
            RESTIC_REST_PASSWORD=$(cat /run/history/transport)
            export RESTIC_REST_PASSWORD
            exec restic --no-cache --cacert /run/history/public.crt \
              -r "$(jq -er .repository /etc/notes-history.json)" -p /run/history/password "$@"
          '';
        })
      ];
      # Provision pins from the independent test console before service startup.
      systemd.services.yen-sync.wantedBy = pkgs.lib.mkForce [];
      virtualisation = {
        diskImage = null;
        emptyDiskImages = [ { size = 512; driveConfig.deviceExtraOpts.serial = "state"; } ];
        fileSystems."/persist" = {
          device = "/dev/disk/by-id/virtio-state";
          fsType = "ext4";
          autoFormat = true;
          neededForBoot = true;
        };
      };
    };
    # Separate append-only HTTPS store, external to the managed plan.
    archive = {
      services.restic.server = {
        enable = true;
        appendOnly = true;
        listenAddress = "9090";
        extraFlags = [ "--tls" "--tls-min-ver" "1.3" "--tls-cert" "/run/archive.crt" "--tls-key" "/run/archive.key" ];
      };
      environment.systemPackages = [ pkgs.openssl ];
      systemd.services.restic-rest-server.wantedBy = pkgs.lib.mkForce [];
      networking.firewall.allowedTCPPorts = [ 9090 ];
    };
    # Simulate a manual device. No resources module, generated NixOS target
    # or trusted access to the desktop's home or private identity.
    mobile = {
      environment.systemPackages = [ pkgs.syncthing ];
      networking.firewall.allowedTCPPorts = [ 22000 ];
      systemd.services.receive = {
        serviceConfig = {
          User = "syncthing";
          StateDirectory = "mobile";
          UMask = "0077";
          ExecStart = "${pkgs.syncthing}/bin/syncthing serve --home=/var/lib/mobile --no-browser";
        };
      };
      users.users.syncthing = { isSystemUser = true; group = "syncthing"; };
      users.groups.syncthing = {};
    };
  };
  testScript = ''
    import re
    import shlex
    from datetime import timedelta

    start_all()
    desk.wait_for_unit("multi-user.target")
    mobile.wait_for_unit("multi-user.target")
    desk.succeed("findmnt -rn -M / -t tmpfs", "findmnt -rn -M /persist -t ext4")
    for path in ${builtins.toJSON (map (s: s.path) node.state)}:
        desk.succeed(f"mountpoint /home/writer/{path}", f"test $(stat -c %U /home/writer/{path}) = writer")
    writer = "runuser -u writer -- "
    home = "/home/writer/.local/state/notes-sync"
    identity = writer + f"syncthing device-id --home={home}"
    desk.succeed(writer + f"syncthing generate --home={home}")
    desktop_id = desk.succeed(identity).strip()
    mobile.succeed("install -d -m700 -o syncthing -g syncthing /var/lib/mobile",
                   "runuser -u syncthing -- syncthing generate --home=/var/lib/mobile")
    pin = mobile.succeed("runuser -u syncthing -- syncthing device-id --home=/var/lib/mobile").strip()
    assert all(re.fullmatch("[A-Z2-7-]{63}", value) for value in (desktop_id, pin))
    desk.succeed("mkdir -m700 /persist/enrollment", f"echo {pin} >/persist/enrollment/mobile")
    folder = "yen-${builtins.hashString "sha256" share.dataset}"
    mobile.succeed(f"""cat >/var/lib/mobile/config.xml <<'END'
    <configuration version="37">
      <device id="{desktop_id}" name="desk"><address>tcp://desk:22000</address></device>
      <folder id="{folder}" type="receiveonly" path="/var/lib/mobile/notes"><device id="{desktop_id}"/></folder>
      <gui enabled="false"/>
      <options><listenAddress>tcp://0.0.0.0:22000</listenAddress>
        <globalAnnounceEnabled>false</globalAnnounceEnabled><localAnnounceEnabled>false</localAnnounceEnabled>
        <relaysEnabled>false</relaysEnabled><natEnabled>false</natEnabled></options>
    </configuration>
    END""", "systemctl start receive")
    desk.succeed(writer + "fish -c 'set -U sample_var persisted; echo hello > ~/vault/note.md; echo scratch > ~/scratch; echo settings > ~/.config/zed/test'",
                 "systemctl start yen-sync")
    mobile.wait_until_succeeds("grep -Fx hello /var/lib/mobile/notes/note.md", timeout=timedelta(seconds=100))
    before = desk.succeed("cat /proc/sys/kernel/random/boot_id")
    desk.shutdown()
    desk.start()
    desk.wait_for_unit("multi-user.target")
    assert before != desk.succeed("cat /proc/sys/kernel/random/boot_id")
    assert desktop_id == desk.succeed(identity).strip()
    desk.succeed("test ! -e /home/writer/scratch", "grep -Fx settings /home/writer/.config/zed/test",
                 writer + "fish -c 'test $sample_var = persisted; and grep -Fx hello ~/vault/note.md'",
                 "systemctl start yen-sync", writer + "fish -c 'echo again > ~/vault/next.md'")
    mobile.wait_until_succeeds("grep -Fx again /var/lib/mobile/notes/next.md", timeout=timedelta(seconds=100))

    # Deletion propagates through sync. Recovery must use a separate history.
    archive.wait_for_unit("multi-user.target")
    archive.succeed("openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:secp384r1 -noenc "
                    "-days 1 -subj /CN=archive -addext subjectAltName=DNS:archive "
                    "-keyout /run/archive.key -out /run/archive.crt",
                    "chown restic /run/archive.key", "chmod 600 /run/archive.key")
    cert = archive.succeed("cat /run/archive.crt")
    desk.succeed("install -d -o writer -g users -m700 /run/history",
                 f"printf %s {shlex.quote(cert)} > /run/history/public.crt",
                 writer + "openssl rand -hex -out /run/history/transport 32",
                 writer + "openssl rand -hex -out /run/history/password 32",
                 "htpasswd -icB /tmp/shared/history.hash writer </run/history/transport")
    archive.succeed("install -m600 -o restic /tmp/shared/history.hash /var/lib/restic/.htpasswd",
                    "rm /tmp/shared/history.hash", "systemctl start restic-rest-server")
    archive.wait_for_open_port(9090)
    repo = writer + "history-repo "
    desk.succeed(repo + "init --repository-version 2")
    snapshot = desk.succeed(repo + "backup --json --one-file-system -- $(jq -er .path /etc/notes-history.json) "
                            "| jq -er 'select(.message_type==\"summary\") | .snapshot_id'").strip()
    assert re.fullmatch("[0-9a-f]{64}", snapshot)
    desk.succeed(writer + "rm /home/writer/vault/note.md")
    mobile.wait_until_succeeds("test ! -e /var/lib/mobile/notes/note.md && test -s /var/lib/mobile/notes/next.md",
                               timeout=timedelta(seconds=100))
    desk.succeed(repo + f"restore {snapshot} --verify --target /run/history/recovered",
                 "grep -Fx hello /run/history/recovered/home/writer/vault/note.md",
                 "test ! -e /run/history/recovered/home/writer/.local",
                 "test ! -e /home/writer/vault/note.md")
  '';
}
