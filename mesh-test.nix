{ inputs, pkgs, fleet }:
let
  inherit (pkgs) lib;
  inherit (fleet) facts;
  # The fourth Linux guest stands in for a manually enrolled phone. Only
  # project those requests for which this fixture contains the real provider.
  only = names: builtins.filter (a: builtins.elem a.app names);
  # The appliance has its own test. Project only the guest present on this VLAN.
  admins = name: map (a: if a.app != "administrator" then a else a // {
    body = a.body // { needs = builtins.filter (n: n.node == "pi") a.body.needs; };
  }) (only [ "administrator" "manageAthena" "manageArtemis" ] facts.hosts.${name});
  hosts = {
    athena = admins "athena" ++ only [ "desktop" "workstation" "strata" "embeddings" "photos" ] facts.hosts.athena ++ [
      { app = "fixture"; body.offers."test/udp" = { port = 5700; endPort = 5702; protocol = "udp"; mesh = true; }; }
    ];
    artemis = admins "artemis" ++ only [ "tablet" ] facts.hosts.artemis;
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
  sync = name: { config, ... }: let
    node = fleet.plan.nodes.${name};
    inherit (inputs) resources;
    inherit (resources.lib.preservation { inherit node; users = config.users.users; }) rows;
    vault = import ./home/vault.nix { inherit pkgs; };
  in {
    imports = [ ./admin-ssh.nix (import ./sync.nix { inherit resources node rows; }) ];
    users = {
      users = {
        cloover = { isSystemUser = true; group = "users"; shell = pkgs.bashInteractive; home = "/home/cloover"; };
        # The resolved host checks ownership of the photo service directories too.
        immich = { isSystemUser = true; group = "immich"; };
        postgres = { isSystemUser = true; group = "postgres"; };
      };
      groups.immich = {};
      groups.postgres = {};
    };
    systemd = {
      services.yen-sync.wantedBy = lib.mkForce [];
      tmpfiles.rules = [
        "d /persist/enrollment/sync 0700 root root -"
        "d /home/cloover 0700 cloover users -"
        "d /home/cloover/.local 0700 cloover users -"
        "d /home/cloover/Documents 0700 cloover users -"
        "d /home/cloover/.local/state 0700 cloover users -"
        "d /home/cloover/.local/share 0700 cloover users -"
        "d /home/cloover/.local/state/syncthing 0700 cloover users -"
        "d /home/cloover/Documents/Vault 0700 cloover users -"
        "d /home/cloover/.local/share/vault-git 0700 cloover users -"
      ];
    };
    environment.systemPackages = [ pkgs.syncthing ] ++ vault.home.packages;
  };
  machine = name: node: { lib, config, ... }: {
    imports = [ (import ./mesh.nix {
      inherit inputs name;
      endpoints = removeAttrs endpoints [ name ];
      dns = name == "pi";
      socks5 = name == "pi";
      root = "/run/enroll";
      node = if name == "athena" && config.specialisation == {} then revoked.nodes.athena else node;
    }) ] ++ lib.optional (builtins.elem name [ "athena" "artemis" ]) (sync name);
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
    import shlex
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
    for port in [2283, 5000, 8081, 9999]:
        athena.succeed(f"systemd-run --unit=port{port} socat TCP4-LISTEN:{port},reuseaddr,fork EXEC:/run/current-system/sw/bin/cat")
    athena.succeed("systemd-run --unit=udp socat UDP4-RECVFROM:5701,fork EXEC:/run/current-system/sw/bin/cat")
    def probe(port, target="athena.awl", proto="TCP4"):
        return f"echo ok | timeout 3 socat -T1 - {proto}:{target}:{port} | grep -qx ok"
    def login(target):
        return ("ssh -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes "
                "-o UserKnownHostsFile=/run/host-pins -o ConnectTimeout=4 "
                "-o KexAlgorithms=mlkem768x25519-sha256 -i /run/operator "
                f"cloover@{target}.awl 'test $(id -un) = cloover && hostname' | grep -Fx {target}")

    with subtest("Independent admin credentials over AWL with pinned host keys"):
        for vm in (athena, artemis):
            vm.wait_for_unit("sshd.service")
            vm.succeed("ssh-keygen -q -t ed25519 -N \"\" -f /run/operator")
        for client, server, name in [(athena, artemis, "artemis"), (artemis, athena, "athena")]:
            host = server.succeed("cat /etc/ssh/ssh_host_ed25519_key.pub").strip()
            key = client.succeed("cat /run/operator.pub").strip()
            client.succeed(f"echo {name}.awl {shlex.quote(host)} > /run/host-pins")
            client.wait_until_succeeds(f"nc -zw2 {name}.awl 22", timeout=45)
            client.fail(login(name))
            server.succeed("install -d -o cloover -g users -m700 /home/cloover/.ssh",
                           f"echo {shlex.quote(key)} > /home/cloover/.ssh/authorized_keys")
            client.succeed(login(name))
        athena.fail("nc -zw2 192.168.1.1 22")
        artemis.fail("nc -zw2 192.168.1.2 22")
    phone.wait_until_succeeds(probe(2283), timeout=55)
    pi.wait_until_succeeds(probe(5000), timeout=55)
    for vm in [pi, phone]:
        vm.fail("nc -zw2 athena.awl 22", "nc -zw2 artemis.awl 22")
    phone.fail(probe(2283, "192.168.1.2"))
    phone.fail(probe(5000))
    with subtest("Computer-only bidirectional vault over AWL"):
        base = "/home/cloover/Documents/Vault"
        home = "/home/cloover/.local/state/syncthing"
        user = "runuser -u cloover -- "
        for vm in [athena, artemis]:
            vm.succeed(user + f"syncthing generate --home={home}", user + "vault-git init")
        for sender, receiver, name in [(artemis, athena, "artemis"), (athena, artemis, "athena")]:
            pin = sender.succeed(user + f"syncthing device-id --home={home}").strip()
            assert pin.replace("-", "").isalnum()
            receiver.succeed(f"echo {pin} >/persist/enrollment/sync/{name}", "systemctl start yen-sync")
            if receiver is athena:
                athena.wait_until_succeeds("ss -lnt | grep -F 10.88.0.1:22000", timeout=30)
        athena.succeed(user + f"sh -c 'echo first > {base}/a.md'", user + "vault-git add a.md",
                       user + "vault-git -c user.email=lab@example.invalid -c user.name=test commit -m initial")
        artemis.wait_until_succeeds(f"grep -Fx first {base}/a.md", timeout=90)
        artemis.succeed(user + f"sh -c 'echo second > {base}/a.md'", f"test ! -e {base}/.git")
        artemis.fail(user + "vault-git rev-parse --verify HEAD")
        athena.wait_until_succeeds(f"grep -Fx second {base}/a.md", timeout=90)
        athena.succeed(user + "vault-git show HEAD:a.md | grep -Fx first")
        phone.fail("nc -zw2 athena.awl 22000")
    pi.succeed(probe(9999, "192.168.1.2"))
    pi.fail(probe(9999))
    pi.fail("nc -zw2 192.168.1.2 22")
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
    artemis.wait_until_succeeds(login("athena"), timeout=40)
    athena.succeed(probe(5000, "127.0.0.1"))
    pi.fail(probe(5000))
    pi.fail(probe(5701, proto="UDP4"))
    artemis.succeed(login("athena"))
    athena.succeed(login("artemis"))
    phone.succeed(probe(2283))
    pi.succeed("systemctl stop awl; cp /run/enroll/pins/pi /run/enroll/pins/athena")
    pi.fail("systemctl start awl")
  '';
}
