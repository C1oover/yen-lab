# Boot one immutable system twice with separate blank VM state directories.
{ pkgs, speakers }:
let
  names = [ "speaker-1" "speaker-2" ];
  localState = name: builtins.head speakers.${name}.state;
  inherit (localState (builtins.head names)) path;
in
assert builtins.all (name: (localState name).path == path &&
  (localState name).workload == "playback") names;
assert path == "/var/lib/player";
pkgs.testers.runNixOSTest {
  name = "yen-instances";
  nodes.template = {
    virtualisation.vlans = [];
    networking.useDHCP = false;
    environment.systemPackages = [ pkgs.openssl ];
    # Test-only identity, generated on each blank volume.
    systemd.services.player = {
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        StateDirectory = "player";
        StateDirectoryMode = "0700";
        UMask = "0077";
      };
      script = ''
        if ! test -e "$STATE_DIRECTORY/identity"; then
          ${pkgs.openssl}/bin/openssl genpkey -algorithm ML-DSA-87 -out "$STATE_DIRECTORY/new"
          mv "$STATE_DIRECTORY/new" "$STATE_DIRECTORY/identity"
        fi
      '';
    };
  };
  testScript = { nodes, ... }: ''
    command = "${pkgs.lib.getExe nodes.template.system.build.vm}"
    first, second = [create_machine(command, name=name) for name in ${builtins.toJSON names}]

    def fingerprint(guest):
        guest.succeed("test $(stat -c %a ${path}/identity) = 600")
        return guest.succeed("set -o pipefail; openssl pkey -in ${path}/identity -pubout | sha256sum")

    try:
        for guest in (first, second):
            guest.start()
        for guest in (first, second):
            guest.wait_for_unit("player.service")
            guest.succeed("test ! -e ${path}/marker")
        assert first.succeed("readlink /run/current-system") == second.succeed("readlink /run/current-system")
        assert fingerprint(first) != fingerprint(second)
        for guest in (first, second):
            original = fingerprint(guest)
            guest.succeed(f"echo {guest.name} > ${path}/marker")
            guest.shutdown()
            guest.start()
            guest.wait_for_unit("player.service")
            assert fingerprint(guest) == original
            guest.succeed(f"grep -Fx {guest.name} ${path}/marker")
    finally:
        first.release()
        second.release()
  '';
}
