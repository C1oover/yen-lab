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
  guest = n: systems.${n}.config.microvm;
  unique = xs: lib.unique xs == xs;
  taps = map (n: builtins.head (guest n).interfaces) nodes.athena.guests;
  pi = builtins.fromJSON systems.pi.config.environment.etc."pi/models.json".text;
in
assert builtins.deepSeq drvs true;
assert nodes.athena.guests == [ "cfingress" "foundryvtt" "home-assistant" "pi" ];
assert nodes.artemis ? mesh && !(nodes ? nixarr);
assert nodes.athena.mesh.tcp == [] && matches "athena" "tcp" "artemis" == [ 22 ];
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
