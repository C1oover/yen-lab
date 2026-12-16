{ pkgs, resolve }:
let
  inherit (pkgs) lib;
  policy = import ../adapters/bcachefs.nix;
  deployment = resolve {
    hosts.test = [ {
      app = "work";
      body.state = {
        copies = { path = "/data/copies"; redundancy.copies = 2; };
        parity = { path = "/data/parity"; redundancy.parity = 1; };
        tier = {
          path = "/data/tier";
          performance = { write = "quick"; rest = "bulk"; read = "quick"; };
        };
      };
    } ];
  };
  targets = { quick = "fast"; bulk = "capacity"; };
  setup = row:
    let opts = policy { inherit row targets; };
        args = lib.mapAttrsToList (k: v: "--${k}=${toString v}") opts;
    in "bcachefs set-file-option " + lib.escapeShellArgs (args ++ [ row.path ]);
  disk = serial: { size = 2048; driveConfig.deviceExtraOpts.serial = serial; };
in pkgs.testers.runNixOSTest {
  name = "yen-storage";
  nodes.disk = {
    networking.hostId = "abcd1234";
    boot.supportedFilesystems = [ "bcachefs" ];
    virtualisation = {
      memorySize = 3072;
      emptyDiskImages = map disk [ "test-fast" "test-bulk1" "test-bulk2" ];
    };
  };
  testScript = ''
    disk.wait_for_unit("multi-user.target")
    disk.succeed("modprobe bcachefs", "udevadm settle", "mkdir /data")
    devices = ["/dev/disk/by-id/virtio-test-" + x for x in ("fast", "bulk1", "bulk2")]
    for device in devices:
        disk.succeed(f"test -b {device}")
    disk.succeed(f"bcachefs format --label fast {devices[0]} --label capacity.a {devices[1]} --label capacity.b {devices[2]}")
    mount = "mount -t bcachefs " + ":".join(devices) + " /data"
    disk.succeed(mount, "mkdir /data/copies /data/parity /data/tier")
    disk.succeed("dd if=/dev/urandom of=/data/copies/existing bs=1M count=1 conv=fsync", "sha256sum /data/copies/existing >/run/original")
    for command in ${builtins.toJSON (map setup deployment.nodes.test.state)}:
        disk.succeed(command)
    for folder in ("copies", "parity", "tier"):
        disk.succeed(f"dd if=/dev/urandom of=/data/{folder}/blob bs=1M count=4 conv=fsync")
    disk.succeed("sha256sum /data/*/blob >/run/before", "sync", "umount /data", "udevadm settle", mount, "sha256sum -c /run/before")
    for folder in ("copies", "parity", "tier"):
        options = disk.succeed(f"bcachefs get-file-option --effective /data/{folder}/blob")
        actual = dict(line.split() for line in options.splitlines())
        if folder == "tier":
            assert actual["foreground_target"] == actual["promote_target"] == "fast"
            assert actual["background_target"] == "capacity"
        else:
            assert actual["data_replicas"] == "2"
            assert actual["erasure_code"] == ("1" if folder == "parity" else "0")
    disk.succeed("sha256sum -c /run/original",
                 "bcachefs get-file-option --effective /data/copies/existing | grep -E '^data_replicas[[:space:]]+2$'")
    disk.succeed("bcachefs fs usage /data", "umount /data")
  '';
}
