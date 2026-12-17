{ inputs, pkgs, fleet }:
let
  inherit (pkgs) lib;
  inherit (fleet) facts;
  # The fourth Linux guest stands in for a manually enrolled phone. Only
  # project those requests for which this fixture contains the real provider.
  only = names: builtins.filter (a: builtins.elem a.app names);
  hosts = {
    athena = only [ "desktop" "workstation" "strata" "embeddings" "photos" ] facts.hosts.athena ++ [
      { app = "fixture"; body.offers."test/udp" = { port = 5700; endPort = 5702; protocol = "udp"; mesh = true; }; }
    ];
    artemis = only [ "administrator" ] facts.hosts.artemis;
    phone = only [ "androidPeer" "photoClient" ] facts.external.android;
  };
  project = apps: inputs.resources.lib.resolve {
    inherit hosts;
    guests.pi = { on = "athena"; inherit apps; };
  };
  plan = project (facts.guests.pi.apps ++ [
    { app = "probe"; body.needs = [ { service = "test/udp"; node = "athena"; mesh = true; } ]; }
  ]);
  revoked = project (map (a: a // { body = removeAttrs a.body [ "needs" ]; }) facts.guests.pi.apps);
  endpoints = { phone = "/ip4/192.168.1.3/tcp/4100"; artemis = "/ip4/192.168.1.1/tcp/4100"; athena = "/ip4/192.168.1.2/tcp/4100"; pi = "/ip4/192.168.1.4/tcp/4100"; };
  machine = name: node: { lib, config, ... }: {
    imports = [ (import ./mesh.nix {
      inherit inputs name;
      endpoints = removeAttrs endpoints [ name ];
      dns = name == "pi";
      socks5 = name == "pi";
      root = "/run/enroll";
      node = if name == "athena" && config.specialisation == {} then revoked.nodes.athena else node;
    }) ];
    specialisation = lib.optionalAttrs (name == "athena") {
      revoked.configuration.environment.etc."revoked".text = "yes";
    };
    systemd = {
      sysusers.enable = true;
      services.agenix-install-secrets.preStart = ''
        ${import ./test-enroll.nix { inherit pkgs name inputs; awl = config.services.awl.package; }}
      '';
      services.awl.wantedBy = lib.mkForce [];
    };
    services.resolved.enable = name == "pi";
    # Simulate applications that open their own ports globally. A separate
    # public listener on the same underlay proves the network is reachable.
    networking.firewall.allowedTCPPorts = lib.optionals (name == "athena") [ 22 2283 5000 8081 9999 ];
    environment.systemPackages = [ pkgs.jq pkgs.socat pkgs.curl pkgs.age pkgs.dig pkgs.netcat-openbsd ];
    virtualisation.memorySize = 1024;
  };
in pkgs.testers.runNixOSTest {
  name = "yen-mesh";
  nodes = lib.mapAttrs machine plan.nodes;
  testScript = ''
    start_all()
    peers = {"athena": athena, "artemis": artemis, "pi": pi, "phone": phone}
    for name, vm in peers.items():
        vm.wait_for_unit("multi-user.target")
        vm.succeed("test $(stat -Lc %a /run/agenix/awl) = 400")
        vm.fail("runuser -u nobody -- test -r /run/agenix/awl")
        vm.succeed("age -d -i /run/enroll/recipient /run/enroll/identity.age | cmp - /run/agenix/awl")
        vm.succeed("test ! -e /run/enroll/authority")
        pin = vm.succeed("cat /run/enroll/pins/" + name).strip()
        assert pin.isalnum()
        for other in peers.values():
            other.wait_for_unit("multi-user.target")
            other.succeed(f"echo {pin} > /run/enroll/pins/{name}")
    for vm in peers.values():
        vm.succeed("systemctl start awl")
    for vm in peers.values():
        vm.wait_until_succeeds("ip link show awl0", timeout=35)
        vm.succeed("test $(stat -c %a /run/awl/config_awl.json) = 600")
        vm.fail("runuser -u nobody -- test -r /run/awl/config_awl.json")
    pi.wait_until_succeeds("nc -zw1 127.0.0.1 8080", timeout=15)
    pi.fail("runuser -u nobody -- nc -zw1 127.0.0.1 8080")
    pi.fail("runuser -u nobody -- nc -zw1 127.0.0.1 8639")
    pi.wait_until_succeeds("dig @127.0.0.66 +short +tries=1 athena.awl A | grep -Fx 10.88.0.1", timeout=20)
    pi.wait_until_succeeds("dig +short +tries=1 athena.awl A | grep -Fx 10.88.0.1", timeout=20)
    pi.fail("journalctl -u awl -b --no-pager | grep -F 'abort setting os dns'")
    for port in [22, 2283, 5000, 8081, 9999]:
        athena.succeed(f"systemd-run --unit=port{port} socat TCP4-LISTEN:{port},reuseaddr,fork EXEC:/run/current-system/sw/bin/cat")
    athena.succeed("systemd-run --unit=udp socat UDP4-RECVFROM:5701,fork EXEC:/run/current-system/sw/bin/cat")
    def probe(port, target="athena.awl", proto="TCP4"):
        return f"echo ok | timeout 3 socat -T1 - {proto}:{target}:{port} | grep -qx ok"
    artemis.wait_until_succeeds(probe(22), timeout=55)
    phone.wait_until_succeeds(probe(2283), timeout=55)
    pi.wait_until_succeeds(probe(5000), timeout=55)
    for vm in [pi, phone]:
        vm.fail(probe(22))
    phone.fail(probe(2283, "192.168.1.2"))
    phone.fail(probe(5000))
    pi.succeed(probe(9999, "192.168.1.2"))
    pi.fail(probe(9999))
    pi.fail(probe(22, "192.168.1.2"))
    for port in [5000, 8081]:
        pi.wait_until_succeeds(probe(port), timeout=15)
        artemis.fail(probe(port))
        pi.fail(probe(port, "192.168.1.2"))
    pi.succeed(probe(5701, proto="UDP4"))
    artemis.fail(probe(5701, proto="UDP4"))
    with subtest("Replace the age recipient without changing the enrolled AWL identity"):
        pi.succeed("systemctl stop awl")
        pi.succeed("cd /run/enroll && umask 077 && age-keygen -o next 2>/dev/null && age-keygen -y next > next.pub && age -R next.pub -o next.age /run/agenix/awl")
        pi.fail("cd /run/enroll && age -d -i recipient next.age >/dev/null 2>&1")
        pi.succeed("cd /run/enroll && mv next recipient && mv next.pub recipient.pub && mv next.age identity.age")
        pi.succeed("systemctl restart agenix-install-secrets agenix-chown")
        pi.succeed("jq -er .peerId /run/agenix/awl | cmp - /run/enroll/pins/pi")
        pi.succeed("systemctl start awl")
    pi.wait_until_succeeds(probe(5000), timeout=40)
    athena.succeed("/run/booted-system/specialisation/revoked/bin/switch-to-configuration test")
    athena.succeed("test -e /etc/revoked; systemctl start awl")
    artemis.wait_until_succeeds(probe(22), timeout=40)
    athena.succeed(probe(5000, "127.0.0.1"))
    pi.fail(probe(5000))
    pi.fail(probe(5701, proto="UDP4"))
    artemis.succeed(probe(22))
    phone.succeed(probe(2283))
    pi.succeed("systemctl stop awl; cp /run/enroll/pins/pi /run/enroll/pins/athena")
    pi.fail("systemctl start awl")
  '';
}
