{ pkgs, resolve, project }:
let
  deployment = external: (resolve {
    hosts = {
      source = [ {
        app = "writer";
        body = {
          site = "east";
          state.documents = { path = "/srv/documents"; backups = 1; };
          state.private = { path = "/srv/private"; class = "local"; };
        };
      } ] ++ pkgs.lib.optional external {
        app = "archive";
        body.vault = { id = "store"; externalSite = "west"; };
      };
    } // pkgs.lib.optionalAttrs (!external) {
      vault = [ { app = "archive"; body = { site = "west"; vault.id = "store"; }; } ];
    };
  }).nodes.source;
  node = deployment true;
  projection = project { inherit node; users.root.group = "root"; };
  task = import ../adapters/restic.nix {
    external.store = { host = "vault"; port = 9090; };
    job = builtins.head node.backups;
    inherit (projection) rows;
  };
  invalid = external: !(builtins.tryEval (builtins.deepSeq (import ../adapters/restic.nix {
    inherit external;
    job = builtins.head node.backups;
    inherit (projection) rows;
  }) true)).success;
  # Transport credentials are created independently of repository passwords.
  client = {
    virtualisation.memorySize = 2048;
    environment.systemPackages = with pkgs; [
      restic age apacheHttpd openssl jq
      (writeShellApplication {
        name = "repo";
        text = ''
          RESTIC_REST_USERNAME=$(hostname)
          RESTIC_REST_PASSWORD=$(cat /run/transport)
          export RESTIC_REST_USERNAME RESTIC_REST_PASSWORD
          exec restic --no-cache --cacert /run/vault.crt -r ${lib.escapeShellArg task.repository} \
            -p /run/password "$@"
        '';
      })
    ];
  };
in
assert invalid {} && invalid { store.host = "user@untrusted"; } && invalid { store = { host = "vault"; port = 0; }; };
assert builtins.length node.backups == 1;
assert (builtins.head node.backups).destination.receiver == null;
assert task == import ../adapters/restic.nix {
  job = builtins.head (deployment false).backups;
  inherit (projection) rows;
};
pkgs.testers.runNixOSTest {
  name = "yen-backup";
  nodes = {
    source = client;
    recovery = client;
    vault = {
      services.restic.server = {
        enable = true;
        appendOnly = true;
        listenAddress = "9090";
        extraFlags = [
          "--tls" "--tls-min-ver" "1.3"
          "--tls-cert" "/run/vault.crt" "--tls-key" "/run/vault.key"
        ];
      };
      environment.systemPackages = [ pkgs.openssl ];
      systemd.services.restic-rest-server.wantedBy = pkgs.lib.mkForce [];
      networking.firewall.allowedTCPPorts = [ 9090 ];
    };
  };
  testScript = ''
    import re
    import shlex

    start_all()
    for guest in (source, vault, recovery):
        guest.wait_for_unit("multi-user.target")

    vault.succeed(
        "openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:secp384r1 -noenc "
        "-days 1 -subj /CN=vault -addext subjectAltName=DNS:vault "
        "-keyout /run/vault.key -out /run/vault.crt",
        "chown restic /run/vault.key", "chmod 600 /run/vault.key",
    )
    cert = vault.succeed("cat /run/vault.crt")
    for client in (source, recovery):
        client.succeed(
            f"printf %s {shlex.quote(cert)} > /run/vault.crt",
            "umask 077 && openssl rand -hex 32 >/run/transport",
            "htpasswd -icB /tmp/shared/$(hostname).hash $(hostname) </run/transport",
        )
    vault.succeed(
        "cat /tmp/shared/{source,recovery}.hash >/var/lib/restic/.htpasswd",
        "chown restic /var/lib/restic/.htpasswd",
        "chmod 600 /var/lib/restic/.htpasswd",
        "rm /tmp/shared/{source,recovery}.hash",
        "systemctl start restic-rest-server",
    )
    vault.wait_for_unit("restic-rest-server.service")

    # The driver passes public material and ciphertext only.
    source.succeed("age-keygen -o /run/upload.age 2>/dev/null")
    recipient = source.succeed("age-keygen -y /run/upload.age").strip()
    recovery.succeed(
        "umask 077 && openssl rand -hex 32 >/run/password",
        "repo init --repository-version 2",
        "umask 077 && openssl rand -hex 32 >/run/upload",
        "repo key add --new-password-file /run/upload",
        f"age -r {shlex.quote(recipient)} -o /tmp/shared/envelope /run/upload",
        "rm /run/upload",
    )
    source.succeed(
        "umask 077 && age -d -i /run/upload.age /tmp/shared/envelope >/run/password",
        "rm /tmp/shared/envelope /run/upload.age",
        "mkdir -p /srv/documents /srv/private",
        "echo synthetic-content-7ef3 >/srv/documents/unique-note-1d2c",
        "echo excluded >/srv/private/local",
        "ln -s unique-note-1d2c /srv/documents/link",
        "chmod 640 /srv/documents/unique-note-1d2c",
        "chown 1100:100 /srv/documents/unique-note-1d2c",
        "touch -d @1600000000 /srv/documents/unique-note-1d2c",
        "repo backup --json --one-file-system -- ${task.path} >/run/receipt",
    )
    snapshot = source.succeed("jq -er 'select(.message_type==\"summary\") | .snapshot_id' /run/receipt").strip()
    assert re.fullmatch("[0-9a-f]{64}", snapshot)
    compare = "sha256sum unique-note-1d2c && stat -c '%u:%g:%a:%Y' unique-note-1d2c && readlink link"
    expected = source.succeed("cd /srv/documents && " + compare)
    vault.succeed("test -s /var/lib/restic/store/config",
                  f"test -s /var/lib/restic/store/snapshots/{snapshot}")
    code, _ = vault.execute("grep -aqEr 'unique-note-1d2c|synthetic-content-7ef3' /var/lib/restic/store")
    assert code == 1, code
    source.fail(f"repo forget {snapshot} >/run/forget.log 2>&1")
    source.succeed("grep -q '403 Forbidden' /run/forget.log")
    source.succeed("rm /run/transport /run/password")
    source.shutdown()

    # Real failure without the recovery key, followed by full data verification.
    recovery.succeed("mv /run/password /run/independent", "openssl rand -hex 32 >/run/password")
    code, _ = recovery.execute(f"repo restore {snapshot} --target /wrong")
    assert code == 12, code
    recovery.succeed("test ! -e /wrong/srv/documents/unique-note-1d2c",
                     "mv /run/independent /run/password")
    # Correct credentials cannot compensate for unavailable ciphertext.
    vault.succeed("mv /var/lib/restic/store/data /var/lib/restic/withheld")
    recovery.fail(f"repo restore {snapshot} --verify --target /incomplete")
    recovery.succeed("test ! -s /incomplete/srv/documents/unique-note-1d2c")
    vault.succeed("mv /var/lib/restic/withheld /var/lib/restic/store/data")
    recovery.succeed("repo check --read-data",
                     f"repo restore {snapshot} --verify --target /restore",
                     "test ! -e /restore/srv/private")
    assert recovery.succeed("cd /restore/srv/documents && " + compare) == expected
  '';
}
