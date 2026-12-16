{ yen, std, resolve, plan }:
let
  fixture = yen.mkFlake { inherit std; } [
    ../adapters/yen.nix
    ({ yen, ... }: {
      imports = [ std.modules.all ];
      yen = {
        host.empty = {};
        host.desktop.users = [ yen.user.ada yen.user.bo ];
        guest.child.on = yen.host.desktop;
        guest.other = {
          on = yen.host.desktop;
          users = [ yen.user.ada ];
        };
        user.ada.use = [ yen.aspects.left yen.aspects.right ];
        user.bo.use = [ yen.aspects.common ];
        aspects = {
          left.use = [ yen.aspects.common ];
          right.use = [ yen.aspects.common ];
          common.resources.state.cache = "shared-name";
          unselected.resources.needs = [ "absent/service" ];
        };
      };
    })
  ];
  nodes = assert fixture.yen.ok; (resolve fixture.resourceFacts).nodes;
  inherit (plan.nodes) studio worker archive;
  edge = builtins.head worker.outgoing;
  destinations = map (job: job.destination.id) studio.backups;
in
  assert builtins.attrNames nodes == [ "child" "desktop" "empty" "other" ];
  assert nodes.desktop.guests == [ "child" "other" ] && nodes.child.parent == "desktop";
  assert nodes.empty.state == [] && nodes.child.state == [];
  assert map (s: s.user) nodes.desktop.state == [ "ada" "bo" ];
  assert map (s: s.user) nodes.other.state == [ "ada" ];
  assert (builtins.head nodes.other.state).origin == "aspect:common";
  assert worker.parent == "studio" && studio.guests == [ "worker" ];
  assert builtins.length studio.incoming == 1 && studio.incoming == worker.outgoing;
  assert edge.consumer.app == "reader" && edge.provider.app == "search";
  assert edge.name == "catalog/search" && edge.port == 5000 && edge.protocol == "tcp";
  assert destinations == [ "offsite" "object-store" ];
  assert builtins.length studio.state == 3;
  assert map (s: s.path) studio.state == [ ".local/share/zed" ".config/zed" "Documents" ];
  assert archive.state == [] && archive.incoming == [] && archive.backups == [];
  assert !(builtins.any (n: builtins.match ".*(writer|studio-papers|Documents).*" (builtins.toJSON n) != null) [ archive worker ]);
  builtins.deepSeq plan true
