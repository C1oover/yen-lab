{ inputs, pkgs, fleet }:
let
  inherit (pkgs) lib;
  inherit (fleet) facts;
  # Isolate a three-machine subset. Remove references to machines outside the lab.
  hosts = {
    athena = builtins.filter (a: a.app != "controls") facts.hosts.athena ++ [
      { app = "fixture"; body.offers."test/udp" = { port = 5700; endPort = 5702; protocol = "udp"; mesh = true; }; }
    ];
    artemis = [ { app = "lab"; body.mesh.address = "10.88.0.2"; } ];
  };
  project = apps: inputs.resources.lib.resolve {
    inherit hosts;
    guests.pi = { on = "athena"; inherit apps; };
  };
  plan = project (facts.guests.pi.apps ++ [
    { app = "probe"; body.needs = [ { service = "test/udp"; node = "athena"; mesh = true; } ]; }
  ]);
  revoked = project (map (a: a // { body = removeAttrs a.body [ "needs" ]; }) facts.guests.pi.apps);
  endpoints = { artemis = "/ip4/192.168.1.1/tcp/4100"; athena = "/ip4/192.168.1.2/tcp/4100"; pi = "/ip4/192.168.1.3/tcp/4100"; };
  machine = name: node: { lib, config, ... }: {
    imports = [ (import ./mesh.nix {
      inherit inputs name endpoints;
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
    environment.systemPackages = [ pkgs.jq pkgs.socat pkgs.curl pkgs.age ];
    virtualisation.memorySize = 1024;
  };
in pkgs.testers.runNixOSTest {
  name = "yen-mesh";
  nodes = lib.mapAttrs machine plan.nodes;
  testScript = ''
    start_all()
    peers = {"athena": athena, "artemis": artemis, "pi": pi}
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
    for port in [22, 5000, 8081]:
        athena.succeed(f"systemd-run --unit=port{port} socat TCP4-LISTEN:{port},reuseaddr,fork EXEC:/run/current-system/sw/bin/cat")
    athena.succeed("systemd-run --unit=udp socat UDP4-RECVFROM:5701,fork EXEC:/run/current-system/sw/bin/cat")
    def probe(port, target="athena.awl", proto="TCP4"):
        return f"echo ok | timeout 3 socat -T1 - {proto}:{target}:{port} | grep -qx ok"
    for vm in [pi, artemis]:
        vm.wait_until_succeeds(probe(22), timeout=55)
    for port in [5000, 8081]:
        pi.wait_until_succeeds(probe(port), timeout=15)
        artemis.fail(probe(port))
        pi.fail(probe(port, "192.168.1.2"))
    pi.succeed(probe(5701, proto="UDP4"))
    artemis.fail(probe(5701, proto="UDP4"))
    pi.succeed("systemctl restart awl")
    pi.wait_until_succeeds(probe(5000), timeout=40)
    athena.succeed("/run/booted-system/specialisation/revoked/bin/switch-to-configuration test")
    athena.succeed("test -e /etc/revoked; systemctl start awl")
    pi.wait_until_succeeds(probe(22), timeout=40)
    pi.fail(probe(5000))
    pi.succeed(probe(22))
    pi.succeed("systemctl stop awl; cp /run/enroll/pins/pi /run/enroll/pins/athena")
    pi.fail("systemctl start awl")
  '';
}
