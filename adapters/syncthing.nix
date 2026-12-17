# One dedicated Syncthing service account per machine. Device IDs are public
# pins provisioned independently. No ambient discovery or automatic enrollment.
{ node, rows, user, group, peers, home, listen ? "tcp://127.0.0.1:22000" }:
{ pkgs, lib, ... }:
let
  c = import ../lib/check.nix;
  folder = binding:
    let
      selected = builtins.filter (s: s.id == binding.stateId) rows;
      row = builtins.head selected;
      readers = builtins.any (p: p.mode == "ro") binding.peers;
      writers = builtins.any (p: p.mode == "rw") binding.peers;
    in c.require (builtins.length selected == 1 && row.owner == user &&
        c.validPath false row.path && row.dataset == binding.dataset && row.sync == binding.mode)
      ("invalid sync owner or path for " + binding.dataset)
      (c.require (!(readers && writers))
        ("Syncthing cannot isolate readers in a multi-writer folder " + binding.dataset)
        {
          inherit (row) path;
          id = "yen-" + builtins.hashString "sha256" binding.dataset;
          type = if binding.mode == "ro" then "receiveonly"
                 else if readers then "sendonly" else "sendreceive";
          devices = map (p: p.node) binding.peers;
        });
  folders = map folder node.sync;
  device = name:
    let peer = peers.${name} or {};
    in c.require (c.validPath false (peer.idFile or null) && builtins.match "/[a-zA-Z0-9._+@/-]+" peer.idFile != null &&
        builtins.isString (peer.address or null) && lib.hasPrefix "tcp://" peer.address)
      ("missing Syncthing enrollment for " + name) { inherit (peer) idFile address; };
  devices = lib.genAttrs (lib.unique (builtins.concatMap (f: f.devices) folders)) device;
  # Validate resolved accounts only when the service is demanded. Reading
  # config.users while the module graph is assembled causes recursion.
  manifest =
    assert c.validPath false home && builtins.match "/[a-zA-Z0-9._+@/-]+" home != null;
    assert user != "root" && c.label user && c.label group;
    assert builtins.all (f: !(lib.hasPrefix (home + "/") (f.path + "/") ||
      lib.hasPrefix (f.path + "/") (home + "/"))) folders;
    pkgs.writeText "syncthing-bindings.json" (builtins.toJSON { inherit folders devices listen home; });
in lib.mkIf (node.sync != []) {
  systemd.services.yen-sync = {
    description = "Synchronize explicitly shared directories";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" "systemd-tmpfiles-setup.service" ];
    unitConfig.RequiresMountsFor = [ home ] ++ map (f: f.path) folders;
    environment = { STNOUPGRADE = "yes"; STNORESTART = "yes"; };
    path = [ pkgs.syncthing ];
    serviceConfig = {
      User = user;
      Group = group;
      LoadCredential = lib.mapAttrsToList (name: peer: "pin-${name}:${peer.idFile}") devices;
      UMask = "0077";
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ReadWritePaths = [ home ] ++ map (f: f.path) folders;
      ExecStartPre = "${pkgs.python3}/bin/python3 -I ${./syncthing-config.py} ${manifest}";
      ExecStart = "${pkgs.syncthing}/bin/syncthing serve --no-browser --home=${home}";
      Restart = "on-failure";
    };
  };
}
