# Host-selected policy on an existing, provisioned bcachefs mount.
{ rows, mount, targets ? {}, before ? [], existing ? false, snapshot ? null }:
{ pkgs, lib, ... }:
let
  c = import ../lib/check.nix;
  policy = import ./bcachefs.nix;
  jobs = builtins.concatMap (row:
    let options = policy { inherit row targets; };
    in lib.optional (options != {}) (
      c.require (c.validPath false row.path && lib.hasPrefix (mount + "/") row.path)
        ("bcachefs policy outside " + mount + " for " + row.id)
        { inherit options; inherit (row) path kind; }
    )) rows;
  manifest = pkgs.writeText "bcachefs-policy.json" (builtins.toJSON { inherit mount jobs existing; });
in
assert c.validPath false mount && builtins.match "/[a-zA-Z0-9._+@/-]+" mount != null;
let
  valid = path: c.validPath false path && lib.hasPrefix (mount + "/") path &&
    builtins.match "/[a-zA-Z0-9._+@/-]+" path != null;
in
assert snapshot == null || (valid snapshot.source && valid snapshot.directory &&
  !lib.hasPrefix (snapshot.source + "/") (snapshot.directory + "/"));
{
  systemd.services.yen-snapshot = lib.mkIf (snapshot != null) {
    description = "Create a read-only bcachefs snapshot on demand";
    unitConfig.RequiresMountsFor = [ mount ];
    path = [ pkgs.bcachefs-tools pkgs.util-linux ];
    serviceConfig = { Type = "oneshot"; UMask = "0077"; };
    script = ''
      set -eu
      findmnt -rn -M ${mount} -t bcachefs
      for path in ${snapshot.source} ${snapshot.directory}; do
        test "$(realpath -e "$path")" = "$path"
        test "$(findmnt -rn -T "$path" -o TARGET)" = ${mount}
      done
      test "$(stat -c '%u:%a' ${snapshot.directory})" = 0:700
      bcachefs subvolume snapshot -r ${snapshot.source} "${snapshot.directory}/$(date -u +%Y%m%dT%H%M%S.%NZ)"
    '';
  };
  boot.supportedFilesystems = [ "bcachefs" ];
  systemd.services.yen-bcachefs = lib.mkIf (jobs != []) {
    description = "Apply and verify declared bcachefs inode policy";
    wantedBy = [ "multi-user.target" ];
    requiredBy = before;
    inherit before;
    after = [ "local-fs.target" "systemd-tmpfiles-setup.service" ];
    unitConfig.RequiresMountsFor = [ mount ];
    path = [ pkgs.util-linux ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      NoNewPrivileges = true;
      PrivateDevices = true;
      ProtectSystem = "strict";
      ReadWritePaths = [ mount ];
      ExecStart = "${pkgs.python3}/bin/python3 -I ${./bcachefs-policy.py} ${manifest}";
    };
  };
}
