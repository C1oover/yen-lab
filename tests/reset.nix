{ pkgs, preservation, resolve, project }:
let
  accounts.alice = {
    isNormalUser = true;
    home = "/home/alice";
    group = "users";
    uid = 1100;
  };
  machine = root:
    let
      node = (resolve {
        hosts.example = [ { app = "policy"; body = { inherit root; }; } ];
        users.example.alice = [ { app = "notes"; body.state = {
          data = "notes";
          vault = ".local/share/vault";
          prefs = { path = ".prefs"; kind = "file"; mode = "0640"; };
        }; } ];
      }).nodes.example;
      projection = project { inherit node; users = accounts; };
    in {
      imports = [ preservation.nixosModules.default ];
      users.users = accounts;
      inherit (projection) preservation;
      virtualisation = pkgs.lib.optionalAttrs (root == "reset") {
        diskImage = null;
        emptyDiskImages = [ {
          size = 128;
          driveConfig.deviceExtraOpts.serial = "test-persist";
        } ];
        fileSystems."/persist" = {
          device = "/dev/disk/by-id/virtio-test-persist";
          fsType = "ext4";
          autoFormat = true;
          neededForBoot = true;
        };
      };
    };
in pkgs.testers.runNixOSTest {
  name = "yen-preservation";
  nodes.reset = machine "reset";
  nodes.native = machine "persistent";
  testScript = ''
    start_all()
    for guest in (reset, native):
        guest.wait_for_unit("multi-user.target")
    reset.succeed("su -s /bin/sh alice -c 'cd /home/alice && touch .local/share/scratch .local/share/vault/kept'")
    native.succeed("install -d -o alice -g users -m 700 /home/alice/notes",
                   "install -o alice -g users -m 640 /dev/null /home/alice/.prefs")
    reset.succeed("findmnt -n -t tmpfs /", "findmnt -n -t ext4 /persist",
                  "mountpoint /home/alice/notes", "mountpoint /home/alice/.prefs")
    native.succeed("findmnt -n -t ext4 /")
    native.fail("mountpoint /home/alice/notes")
    for guest in (reset, native):
        before = guest.succeed("cat /proc/sys/kernel/random/boot_id")
        guest.succeed("su -s /bin/sh alice -c 'cd /home/alice && echo keep > notes/data && echo prefs > .prefs && echo temporary > scratch'",
                      "grep -Fx temporary /home/alice/scratch", "sync")
        guest.shutdown()
        guest.start()
        guest.wait_for_unit("multi-user.target")
        assert guest.succeed("cat /proc/sys/kernel/random/boot_id") != before
        guest.succeed("grep -Fx keep /home/alice/notes/data", "grep -Fx prefs /home/alice/.prefs",
                      "stat -c '%U:%G:%a' /home/alice/notes | grep -Fx alice:users:700",
                      "stat -c '%U:%G:%a' /home/alice/.prefs | grep -Fx alice:users:640")
    reset.succeed("test -e /home/alice/.local/share/vault/kept", "test ! -e /home/alice/.local/share/scratch",
                  "su -s /bin/sh alice -c 'test -w /home/alice/.local/share'")
    reset.succeed("test ! -e /home/alice/scratch", "grep -Fx keep /persist/home/alice/notes/data")
    native.succeed("grep -Fx temporary /home/alice/scratch")
  '';
}
