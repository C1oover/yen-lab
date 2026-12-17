{ resources, node }:
{ config, lib, pkgs, ... }:
let
  projection = resources.lib.preservation { inherit node; users = config.users.users; };
  identity = lib.findSingle (s: s.app == "notes" && s.key == "identity")
    (throw "missing sync identity") (throw "ambiguous sync identity") projection.rows;
  history = resources.lib.experimental.restic {
    inherit (projection) rows;
    job = lib.findSingle (j: j.requestedBy == "aspect:notes")
      (throw "missing history job") (throw "ambiguous history job") node.backups;
    external.archive = { host = "archive"; port = 9090; };
  };
  transport = resources.lib.experimental.syncthing {
    inherit node;
    inherit (projection) rows;
    inherit (identity) group;
    user = identity.owner;
    home = identity.path;
    peers.mobile = { idFile = "/persist/enrollment/mobile"; address = "tcp://mobile:22000"; };
  };
in {
  config = lib.mkMerge [
    {
      inherit (projection) preservation;
      environment.etc."notes-history.json".text = builtins.toJSON history;
    }
    (transport { inherit lib pkgs; })
  ];
}
