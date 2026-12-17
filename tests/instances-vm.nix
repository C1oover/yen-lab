# Boot one immutable system twice with separate blank VM state directories.
{ pkgs, replicas, modules }:
let
  names = [ "replica-1" "replica-2" ];
  localState = name: builtins.head replicas.${name}.state;
  inherit (localState (builtins.head names)) path;
in
assert builtins.all (name: (localState name).path == path &&
  (localState name).workload == "sample") names;
assert path == "/var/lib/probe";
pkgs.testers.runNixOSTest {
  name = "yen-instances";
  nodes.template = {
    virtualisation.vlans = [];
    networking.useDHCP = false;
    imports = modules;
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
            guest.wait_for_unit("probe.service")
            guest.succeed("test ! -e ${path}/marker")
        assert first.succeed("readlink /run/current-system") == second.succeed("readlink /run/current-system")
        assert fingerprint(first) != fingerprint(second)
        for guest in (first, second):
            original = fingerprint(guest)
            guest.succeed(f"echo {guest.name} > ${path}/marker")
            guest.shutdown()
            guest.start()
            guest.wait_for_unit("probe.service")
            assert fingerprint(guest) == original
            guest.succeed(f"grep -Fx {guest.name} ${path}/marker")
    finally:
        first.release()
        second.release()
  '';
}
