let
  resolve = import ../default.nix;
  instances = import ../lib/instances.nix;
  rejects = value: !(builtins.tryEval (builtins.deepSeq value true)).success;
  repeated = count: instances { prefix = "room"; inherit count; } { users = []; };
  player = { app = "player"; body.state.data = "/srv/data"; };
  ui = { app = "ui"; body.needs = [ "media/play" ]; };
  group = { node = "room"; name = "console"; apps = [ ui player ]; };
  facts = {
    hosts.room = [];
    hosts.hub = [ { app = "controller"; body.offers."media/play" = 5000; } ];
    workloads.local = group;
  };
  inherit (resolve facts) nodes;
  direct = (resolve { hosts.room = [ player ]; }).nodes.room;
  edge = builtins.head nodes.room.outgoing;
in {
  fixedOrdinal = (repeated 1).room-1 == (repeated 20).room-1;
  emptyGroup = repeated 0 == {};
  negativeCount = rejects (repeated (-1));
  fractionalCount = rejects (repeated 1.5);
  badPrefix = rejects (instances { prefix = "bad/name"; count = 2; } {});
  stableState = (builtins.head nodes.room.state).id == (builtins.head direct.state).id;
  explicitMembership = nodes.room.workloads == [
    { name = "console"; user = null; apps = [ "player" "ui" ]; }
  ];
  scopedConsumer = edge.consumer.workload == "console" && edge.consumer.app == "ui" &&
    nodes.hub.incoming == [ edge ] && !(nodes.hub ? workloads);
  groupOrder = nodes == (resolve (facts // {
    workloads.local = group // { apps = [ player ui ]; };
  })).nodes;
  rejectRepeatedMember = rejects (resolve (facts // { hosts = facts.hosts // { room = [ player ]; }; }));
  rejectDuplicateGroup = rejects (resolve (facts // { workloads = { a = group; b = group; }; }));
  rejectMissingPlacement = rejects (resolve (facts // { workloads.local = group // { node = "gone"; }; }));
  rejectMachinePolicy = rejects (resolve (facts // {
    workloads.local = group // { apps = [ { app = "override"; body.root = "reset"; } ]; };
  }));
}
