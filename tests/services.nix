let
  resolve = import ../default.nix;
  # Synthetic scale fixture only. Enrolled machines have independent names.
  sample = prefix: count: builtins.listToAttrs (builtins.genList (n: {
    name = prefix + "-" + toString (n + 1);
    value = [];
  }) count);
  inherit (builtins) all attrValues concatMap elem length;
  service = "example/status";
  probe = { app = "probe"; body.offers.${service} = { port = 5000; perNode = true; }; };
  request = spec: { app = "controller"; body.needs = [ ({ inherit service; } // spec) ]; };
  hosts = builtins.mapAttrs (_: _: [ probe ]) (sample "replica" 3);
  fleet = spec: (resolve { hosts = hosts // { hub = [ (request spec) ]; }; }).nodes;
  targets = node: map (e: e.provider.node) node.outgoing;
  everyone = { select = "all"; };
  broad = fleet everyone;
  narrow = fleet { node = "replica-2"; };
  local = (resolve { hosts = builtins.mapAttrs (_: apps:
    apps ++ [ (request { select = "local"; }) ]) hosts; }).nodes;
  guests = parent: (resolve {
    inherit hosts;
    guests.remote = { on = parent; apps = [ (request { select = "parent"; }) ]; };
  }).nodes;
  consumers = sample "client" 20;
  clients = spec: builtins.mapAttrs (_: _: [ (request spec) ]) consumers;
  mesh = (resolve { hosts = hosts // clients everyone; }).nodes;
  pool = servers: (resolve { hosts = servers // clients { select = "any"; }; }).nodes;
  initial = pool hosts;
  expanded = pool (hosts // { new = [ probe ]; });
  reduced = pool (builtins.removeAttrs hosts [ "replica-1" ]);
  incoming = node: length node.incoming;
  matches = nodes: all (n: all (e: elem e nodes.${e.provider.node}.incoming) n.outgoing &&
    all (e: elem e nodes.${e.consumer.node}.outgoing) n.incoming) (attrValues nodes);
in {
  repeatedIdle = all (n: n.incoming == [] && n.outgoing == [] && length n.offers == 1)
    (attrValues (resolve { inherit hosts; }).nodes);
  allProviders = targets broad.hub == builtins.attrNames hosts && matches broad;
  revokeFanout = targets narrow.hub == [ "replica-2" ] &&
    incoming narrow.replica-1 == 0 && incoming narrow.replica-3 == 0 && matches narrow;
  eachLocal = all (name: targets local.${name} == [ name ]) (builtins.attrNames hosts);
  parentMoves = targets (guests "replica-1").remote == [ "replica-1" ] &&
    targets (guests "replica-2").remote == [ "replica-2" ] &&
    (guests "replica-2").replica-1.incoming == [];
  manyToMany = length (concatMap (n: n.incoming) (attrValues mesh)) == 60 &&
    all (name: incoming mesh.${name} == 20) (builtins.attrNames hosts) && matches mesh;
  exactlyOne = all (name: length initial.${name}.outgoing == 1) (builtins.attrNames consumers) &&
    matches initial && matches expanded && matches reduced;
  minimalRemapping = all (name:
    let before = targets initial.${name}; after = targets reduced.${name};
    in (targets expanded.${name} == before || targets expanded.${name} == [ "new" ]) &&
      (before == [ "replica-1" ] || before == after) && !(elem "replica-1" after))
    (builtins.attrNames consumers);
  uniqueString = (resolve { hosts = { a = [ probe ]; b = [
    { app = "listener"; body.needs = [ service ]; }
  ]; }; }).nodes.b.outgoing != [];
}
