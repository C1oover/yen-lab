{ yen, std, resolve, speakers, speakerPlan }:
let
  inherit (builtins) attrNames attrValues head length;
  edges = (speakerPlan 20).nodes.controller.outgoing;
  stateIds = map (node: (head node.state).id) (attrValues speakers);
  fixture = yen.mkFlake { inherit std; } [
    ../adapters/yen.nix
    ({ yen, ... }: {
      imports = [ std.modules.all ];
      yen = {
        host.box = { users = [ yen.user.lee ]; workloads = [ yen.workload.screen ]; };
        guest.child = { on = yen.host.box; workloads = [ yen.workload.screen ]; };
        user.lee.workloads = [ yen.workload.screen ];
        workload.screen.use = [ yen.aspects.ui ];
        aspects.ui.resources.needs = [ "catalog/search" ];
        host.catalog.use = [ yen.aspects.search ];
        aspects.search.resources.offers."catalog/search" = 5000;
      };
    })
  ];
  nodes = assert fixture.yen.ok; (resolve fixture.resourceFacts).nodes;
in
assert length edges == 20;
assert builtins.all (e: e.provider.workload == "playback" &&
  speakers.${e.provider.node}.incoming == [ e ]) edges;
assert length stateIds == 20 && length (attrNames (builtins.groupBy (id: id) stateIds)) == 20;
assert builtins.removeAttrs (speakerPlan 21).nodes [ "controller" "speaker-21" ] == speakers;
assert builtins.all (n: (head n.state).workload == "playback") (attrValues speakers);
assert nodes.child.parent == "box" && length nodes.child.outgoing == 1;
assert length nodes.box.outgoing == 2 && length nodes.catalog.incoming == 3;
assert builtins.all (edge: edge.consumer.workload == "screen") nodes.catalog.incoming;
assert builtins.any (edge: edge.consumer.user == "lee" && edge.consumer.node == "box") nodes.catalog.incoming;
true
