let
  resolve = import ../default.nix;
  instances = import ../lib/instances.nix;
  inherit (builtins) all attrValues concatMap elem length;
  service = "audio/play";
  player = { app = "player"; body.offers.${service} = { port = 5000; perNode = true; }; };
  request = spec: { app = "controller"; body.needs = [ ({ inherit service; } // spec) ]; };
  peers = instances { prefix = "speaker"; count = 3; } { apps = [ player ]; };
  hosts = builtins.mapAttrs (_: instance: instance.apps) peers;
  fleet = spec: (resolve { hosts = hosts // { hub = [ (request spec) ]; }; }).nodes;
  targets = node: map (e: e.provider.node) node.outgoing;
  everyone = { select = "all"; };
  broad = fleet everyone;
  narrow = fleet { node = "speaker-2"; };
  local = (resolve { hosts = builtins.mapAttrs (_: apps:
    apps ++ [ (request { select = "local"; }) ]) hosts; }).nodes;
  guests = parent: (resolve {
    inherit hosts;
    guests.remote = { on = parent; apps = [ (request { select = "parent"; }) ]; };
  }).nodes;
  consumers = instances { prefix = "client"; count = 20; } {};
  clients = spec: builtins.mapAttrs (_: _: [ (request spec) ]) consumers;
  mesh = (resolve { hosts = hosts // clients everyone; }).nodes;
  pool = servers: (resolve { hosts = servers // clients { select = "any"; }; }).nodes;
  initial = pool hosts;
  expanded = pool (hosts // { new = [ player ]; });
  reduced = pool (builtins.removeAttrs hosts [ "speaker-1" ]);
  incoming = node: length node.incoming;
  matches = nodes: all (n: all (e: elem e nodes.${e.provider.node}.incoming) n.outgoing &&
    all (e: elem e nodes.${e.consumer.node}.outgoing) n.incoming) (attrValues nodes);
in {
  repeatedIdle = all (n: n.incoming == [] && n.outgoing == [] && length n.offers == 1)
    (attrValues (resolve { inherit hosts; }).nodes);
  allProviders = targets broad.hub == builtins.attrNames hosts && matches broad;
  revokeFanout = targets narrow.hub == [ "speaker-2" ] &&
    incoming narrow.speaker-1 == 0 && incoming narrow.speaker-3 == 0 && matches narrow;
  eachLocal = all (name: targets local.${name} == [ name ]) (builtins.attrNames hosts);
  parentMoves = targets (guests "speaker-1").remote == [ "speaker-1" ] &&
    targets (guests "speaker-2").remote == [ "speaker-2" ] &&
    (guests "speaker-2").speaker-1.incoming == [];
  manyToMany = length (concatMap (n: n.incoming) (attrValues mesh)) == 60 &&
    all (name: incoming mesh.${name} == 20) (builtins.attrNames hosts) && matches mesh;
  exactlyOne = all (name: length initial.${name}.outgoing == 1) (builtins.attrNames consumers) &&
    matches initial && matches expanded && matches reduced;
  minimalRemapping = all (name:
    let before = targets initial.${name}; after = targets reduced.${name};
    in (targets expanded.${name} == before || targets expanded.${name} == [ "new" ]) &&
      (before == [ "speaker-1" ] || before == after) && !(elem "speaker-1" after))
    (builtins.attrNames consumers);
  uniqueString = (resolve { hosts = { a = [ player ]; b = [
    { app = "listener"; body.needs = [ service ]; }
  ]; }; }).nodes.b.outgoing != [];
}
