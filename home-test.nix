# Exercise the exact user state projection without a GPU or real disks.
{ inputs, pkgs, fleet, system }:
let
  node = fleet.plan.nodes.artemis;
  projected = inputs.resources.lib.preservation {
    inherit node;
    users = system.config.users.users;
    backing = "/persist/live";
  };
  paths = map (s: s.path) (builtins.filter (s: s.user == "cloover") projected.rows);
  home = system.config.home-manager.users.cloover;
in pkgs.testers.runNixOSTest {
  name = "desktop-state";
  nodes.desk = {
    imports = [ inputs.preservation.nixosModules.default ./boxes.nix ];
    inherit (projected) preservation;
    users.users.cloover = { isNormalUser = true; homeMode = "0700"; };
    environment.etc."zshrc-test".source = home.home.file.".config/zsh/.zshrc".source;
    environment.systemPackages = [ pkgs.zsh ];
    virtualisation = {
      diskImage = null;
      emptyDiskImages = [ { size = 512; driveConfig.deviceExtraOpts.serial = "state"; } ];
      fileSystems."/persist" = {
        device = "/dev/disk/by-id/virtio-state";
        fsType = "ext4";
        autoFormat = true;
        neededForBoot = true;
      };
    };
  };
  testScript = ''
    desk.start()
    desk.wait_for_unit("multi-user.target")
    desk.succeed("zsh -n /etc/zshrc-test")
    for path in ${builtins.toJSON paths}:
        desk.succeed(f"mountpoint {path}", f"runuser -u cloover -- test -w {path}")
    for path in [".config", ".local/share", ".local/state", "Documents"]:
        desk.succeed(f"runuser -u cloover -- test -w /home/cloover/{path}")
    desk.succeed("runuser -u cloover -- touch /home/cloover/Documents/Vault/kept /home/cloover/gone")
    desk.fail("runuser -u boxdev -- test -r /home/cloover/Documents/Vault/kept")
    desk.succeed("test $(stat -c %a /persist/boxdev) = 700")
    desk.shutdown()
    desk.start()
    desk.wait_for_unit("multi-user.target")
    desk.succeed("test -e /home/cloover/Documents/Vault/kept", "test ! -e /home/cloover/gone")
  '';
}
