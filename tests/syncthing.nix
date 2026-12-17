{ pkgs, resolve }:
let
  claim = mode: {
    app = "notes";
    body = {
      runAs = "writer";
      state = {
        published = { path = "/srv/published"; dataset = "notes/published"; sync = mode; };
        shared = { path = "/srv/shared"; dataset = "notes/shared"; sync = "rw"; };
      };
    };
  };
  plan = resolve { hosts = { left = [ (claim "rw") ]; right = [ (claim "ro") ]; }; };
  machine = name: peer:
    let
      node = plan.nodes.${name};
      inherit (node) state;
    in {
      imports = [ (import ../adapters/syncthing.nix {
        inherit node;
        rows = state;
        user = "writer";
        group = "users";
        home = "/var/lib/sync";
        listen = "tcp://0.0.0.0:22000";
        peers.${peer} = { address = "tcp://${peer}:22000"; idFile = "/run/peer-id"; };
      }) ];
      users.users.writer = { isNormalUser = true; group = "users"; };
      environment.systemPackages = [ pkgs.syncthing ];
      networking.firewall.allowedTCPPorts = [ 22000 ];
      systemd.tmpfiles.rules = map (path: "d ${path} 0700 writer users -")
        [ "/var/lib/sync" "/srv/published" "/srv/shared" ];
      systemd.services.yen-sync.wantedBy = pkgs.lib.mkForce [];
    };
in pkgs.testers.runNixOSTest {
  name = "yen-sync";
  nodes = { left = machine "left" "right"; right = machine "right" "left"; };
  testScript = ''
    import re
    from datetime import timedelta
    start_all()
    def enroll(guest):
        guest.wait_for_unit("multi-user.target")
        guest.succeed("runuser -u writer -- syncthing generate --home=/var/lib/sync")
        pin = guest.succeed("runuser -u writer -- syncthing device-id --home=/var/lib/sync").strip()
        assert re.fullmatch("[A-Z2-7-]{63}", pin)
        return pin

    a, b = enroll(left), enroll(right)
    assert a != b
    for guest, pin in [(left, b), (right, a)]:
        guest.succeed(f"echo {pin} >/run/peer-id", "systemctl start yen-sync")
        guest.wait_for_open_port(22000, timeout=timedelta(seconds=30))
    left.succeed("runuser -u writer -- sh -c 'echo original >/srv/published/a; echo first >/srv/shared/a'")
    for command in ["grep -Fx original /srv/published/a", "grep -Fx first /srv/shared/a"]:
        right.wait_until_succeeds(command, timeout=timedelta(seconds=90))
    right.succeed("runuser -u writer -- sh -c 'echo local >/srv/published/b; echo second >/srv/shared/b'")
    left.wait_until_succeeds("grep -Fx second /srv/shared/b", timeout=timedelta(seconds=90))
    right.succeed("systemctl restart yen-sync")
    left.succeed("runuser -u writer -- sh -c 'echo again >/srv/published/c'")
    right.wait_until_succeeds("grep -Fx again /srv/published/c", timeout=timedelta(seconds=90))
    left.succeed("test ! -e /srv/published/b", "grep -Fx original /srv/published/a")
  '';
}
