# Single-contract interoperability fixture, deliberately outside the public API.
{ pkgs, plan, facts, resolve }:
let
  inherit (pkgs) lib;
  worker = facts.guests.worker;
  revoked = resolve (facts // {
    guests = facts.guests // {
      worker = worker // { apps = builtins.filter (a: a.app != "reader") worker.apps; };
    };
  });
  edge = plan.nodes.worker.outgoing;
  request = lib.head edge;
  port = toString request.port;
  tunnelPort = 9443;
  group = "SecP384r1MLKEM1024";
  cipher = "TLS_AES_256_GCM_SHA384";
  tls = "-tls1_3 -sigalgs mldsa87 -verify_return_error -no-CApath -no-CAstore";
  common = {
    environment.systemPackages = [ pkgs.openssl pkgs.curl pkgs.netcat-openbsd ];
    users.groups.reader = {};
    users.users.reader = { isSystemUser = true; group = "reader"; };
  };
  transport = node: import ../adapters/tls.nix {
    inherit pkgs node;
    autostart = false;
    bind = { edge, client }: {
      name = "protected";
      port = tunnelPort;
      key = "/run/identity/key";
      cert = "/run/identity/cert";
      peerCert = "/run/peer.pem";
    } // lib.optionalAttrs client { host = edge.provider.node; account = "reader"; };
  };
in
assert builtins.length edge == 1 && request.consumer.app == "reader" && request.consumer.node == "worker";
assert request.provider.node == plan.nodes.worker.parent && request.provider.node == "studio";
assert request.protocol == "tcp" && request.requires.scope == "application";
assert plan.nodes.studio.incoming == edge && revoked.nodes.studio.incoming == [];
assert revoked.nodes.worker.outgoing == [];
pkgs.testers.runNixOSTest {
  name = "yen-service";
  nodes = {
    worker = lib.mkMerge [ common (transport plan.nodes.worker) ];
    stranger = common;
    studio = { config, ... }: {
      imports = [ common ];
      config = lib.mkMerge [
        # Keep intentional public ingress on an independent listener.
        {
          services.nginx = {
            enable = true;
            virtualHosts.public.locations."/".return = "200 'public-test'";
            virtualHosts.private = {
              listen = [ { addr = "127.0.0.1"; inherit (request) port; } ];
              locations."/".return = "200 'private-test'";
            };
          };
          networking.firewall.allowedTCPPorts = [ 80 ];
          specialisation.revoked.configuration = transport revoked.nodes.studio;
        }
        (lib.mkIf (config.specialisation != {}) (transport plan.nodes.studio))
      ];
    };
  };
  testScript = ''
    import shlex

    start_all()
    for guest in (studio, worker, stranger):
        guest.wait_for_unit("multi-user.target")
        guest.succeed(
            "mkdir /run/identity",
            "openssl req -x509 -newkey ML-DSA-87 -noenc -days 1 "
            "-subj /CN=$(hostname) -addext basicConstraints=critical,CA:FALSE "
            "-keyout /run/identity/key -out /run/identity/cert",
            "chmod 600 /run/identity/key",
            "chmod 644 /run/identity/cert",
        )

    with subtest("TLS 1.3 and the same AES cipher can negotiate either group"):
        studio.succeed(
            "systemd-run --unit=control openssl s_server -accept 127.0.0.1:9444 -www "
            "-cert /run/identity/cert -key /run/identity/key -tls1_3 "
            "-groups secp384r1:${group} -ciphersuites ${cipher}"
        )
        studio.wait_for_open_port(9444)
        for group in ("secp384r1", "${group}"):
            studio.succeed(
                "printf 'GET / HTTP/1.0\\r\\n\\r\\n' | timeout 10 openssl s_client "
                "-connect 127.0.0.1:9444 -verify_hostname studio -CAfile /run/identity/cert "
                f"${tls} -brief -ign_eof -groups {group} -ciphersuites ${cipher} "
                ">/run/control-response 2>/run/control-handshake",
                "grep -q '200 ok' /run/control-response",
                "grep -q TLSv1.3 /run/control-handshake",
                "grep -q ${cipher} /run/control-handshake",
                f"grep -i {group} /run/control-handshake",
            )
        studio.succeed("systemctl stop control")

    def trust(destination, peer):
        cert = peer.succeed("cat /run/identity/cert")
        destination.succeed(f"printf %s {shlex.quote(cert)} > /run/peer.pem")

    trust(studio, worker)
    for client in (worker, stranger):
        trust(client, studio)
        client.succeed("chown reader /run/identity/key")
    studio.succeed("systemctl start yen-tls-protected.service")
    studio.wait_for_unit("yen-tls-protected.service")
    studio.wait_for_open_port(${toString tunnelPort})

    socket = "/run/yen-tls-protected/socket"
    worker.succeed("systemctl start yen-tls-protected")
    local = f"curl -fsS --max-time 5 --unix-socket {socket} http://localhost/"
    worker.wait_until_succeeds("runuser -u reader -- " + local + " | grep -Fx private-test")
    worker.fail("runuser -u nobody -- " + local)

    def connect(group="${group}", cipher="${cipher}"):
        return (
            "printf 'GET / HTTP/1.0\\r\\n\\r\\n' | timeout 10 runuser -u reader -- "
            "openssl s_client -connect studio:${toString tunnelPort} -servername studio -verify_hostname studio "
            "${tls} -CAfile /run/peer.pem -cert /run/identity/cert -key /run/identity/key "
            f"-groups {group} -ciphersuites {cipher} -brief -ign_eof "
            ">/run/response 2>/run/handshake"
        )

    def allowed():
        worker.succeed(connect(), "grep -q 'private-test' /run/response",
                       "grep -q 'TLSv1.3' /run/handshake",
                       "grep -qi 'ML-DSA-87' /run/handshake",
                       "grep -qi '${group}' /run/handshake",
                       "grep -q '${cipher}' /run/handshake")

    def denied(client, command):
        client.fail(command)
        client.succeed("test ! -s /run/response")

    public = "curl -fsS --max-time 5 http://studio/ | grep -Fx public-test"
    stranger.succeed(public)
    allowed()
    worker.fail("runuser -u nobody -- test -r /run/identity/key")
    stranger.succeed("nc -zw 3 studio ${toString tunnelPort}")
    denied(stranger, connect())
    stranger.succeed("grep -Ei 'alert|certificate' /run/handshake")
    worker.fail("curl -fsS --max-time 5 http://studio:${toString tunnelPort}/")

    def only_local():
        studio.succeed("curl -fsS http://127.0.0.1:${port}/ | grep -Fx private-test")
        worker.fail("nc -zw 1 studio ${port}")
        stranger.fail("nc -zw 1 studio ${port}")

    only_local()
    denied(worker, connect(group="secp384r1"))
    denied(worker, connect(cipher="TLS_AES_128_GCM_SHA256"))
    denied(worker, connect().replace("mldsa87", "ecdsa_secp384r1_sha384"))
    allowed()
    studio.succeed("systemctl stop yen-tls-protected")
    denied(worker, connect())
    worker.fail("nc -zw 3 studio ${toString tunnelPort}")
    only_local()
    studio.succeed("systemctl start yen-tls-protected")
    studio.wait_for_open_port(${toString tunnelPort})
    allowed()
    studio.succeed("/run/booted-system/specialisation/revoked/bin/switch-to-configuration test")
    studio.fail("systemctl is-active yen-tls-protected.service")
    worker.fail("runuser -u reader -- " + local)
    worker.fail("nc -zw 3 studio ${toString tunnelPort}")
    only_local()
    denied(worker, connect())
    stranger.succeed(public)
  '';
}
