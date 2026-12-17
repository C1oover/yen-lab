{ pkgs, systems, fleet, media, drvs }:
let
  inherit (fleet.plan) nodes;
  inherit (pkgs) lib;
  matches = name: protocol: src: lib.sort builtins.lessThan (map (e: e.port)
    (builtins.filter (e: e.consumer.node == src && e.protocol == protocol) nodes.${name}.incoming));
  niri = name: let
    etc = systems.${name}.config.environment.etc;
    config = pkgs.writeText "config.kdl" etc."niri/config.kdl".text;
    outputs = pkgs.writeText "outputs.kdl" etc."niri/outputs.kdl".text;
  in ''
    mkdir ${name}
    cp ${config} ${name}/config.kdl
    cp ${outputs} ${name}/outputs.kdl
    ${pkgs.niri}/bin/niri validate -c ${name}/config.kdl
  '';
  desktop = name:
    let
      cfg = systems.${name}.config;
      hm = cfg.home-manager.users.cloover;
      lock = builtins.fromJSON cfg.environment.etc."dms/cli-policy.json".text;
    in assert cfg.programs.nix-ld.enable && cfg.programs.steam.enable && !cfg.programs.gamescope.enable;
       assert hm.programs.zsh.enable && hm.programs.atuin.settings.auto_sync == false;
       assert cfg.users.users.cloover.homeMode == "0700" && cfg.users.users.boxdev.home == "/persist/boxdev";
       assert lock.disable_lock_ipc_unlock && lock.lock_settings.lockBeforeSuspend;
       assert cfg.programs.dux-shell.enable && !cfg.services.geoclue2.enable;
       assert (builtins.head nodes.${name}.sync).mode == "rw";
       assert builtins.length nodes.${name}.sync == 1;
       assert cfg.systemd.timers.yen-snapshot.timerConfig.OnCalendar == "daily";
       true;
  guest = n: systems.${n}.config.microvm;
  unique = xs: lib.unique xs == xs;
  taps = map (n: builtins.head (guest n).interfaces) nodes.athena.guests;
  pi = builtins.fromJSON systems.pi.config.environment.etc."pi/models.json".text;
in
assert builtins.deepSeq drvs true;
assert desktop "athena" && desktop "artemis";
assert lib.sort builtins.lessThan systems.athena.config.services.restic.backups.history.paths
  == [ "/var/backup/postgresql" "/var/lib/immich" ];
assert nodes.athena.guests == [ "cfingress" "foundryvtt" "home-assistant" "pi" ];
assert nodes.artemis ? mesh && !(nodes ? nixarr);
assert nodes.athena.mesh.tcp == [] && matches "athena" "tcp" "artemis" == [ 22 22000 ];
assert nodes.artemis.mesh.tcp == [] && matches "artemis" "tcp" "athena" == [ 22 ];
assert matches "pi" "tcp" "artemis" == [ 22 ];
assert matches "home-assistant" "tcp" "artemis" == [ 22 ];
assert matches "athena" "tcp" "android" == [ 2283 ];
assert matches "home-assistant" "tcp" "android" == [ 8123 ];
assert builtins.length fleet.plan.external.android.outgoing == 2;
assert !(fleet.plan.external.iphone ? mesh) && fleet.plan.external.iphone.outgoing == [];
assert !(builtins.elem 30000 systems.foundryvtt.config.networking.firewall.allowedTCPPorts);
assert matches "athena" "tcp" "pi" == [ 5000 8081 ];
assert matches "pi" "tcp" "athena" == [ 22 ];
assert matches "home-assistant" "tcp" "athena" == [ 22 8123 ];
assert matches "foundryvtt" "tcp" "athena" == [ 30000 ];
assert matches "foundryvtt" "tcp" "cfingress" == [ 30000 ];
assert unique (map (t: t.id) taps) && unique (map (t: t.mac) taps);
assert pi.providers.strata.baseUrl == "http://athena.awl:5000/v1";
assert builtins.length media.plan.nodes.nixarr.incoming == 13;
assert builtins.all (e: e.consumer.node == "athena") media.plan.nodes.nixarr.incoming;
pkgs.runCommand "yen-slice-fleet" {} ''
  ${niri "athena"}
  ${niri "artemis"}
  touch "$out"
''
