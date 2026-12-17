{ yen, std, resolve }:
let
  fixture = yen.mkFlake { inherit std; } [
    ../adapters/yen.nix
    ({ yen, ... }: {
      imports = [ std.modules.all ];
      yen = {
        host.box.users = [ yen.user.lee ];
        guest.child = { on = yen.host.box; users = [ yen.user.lee ]; };
        user.lee.use = [ yen.aspects.desktop ];
        aspects = {
          desktop.use = [ yen.aspects.editor yen.aspects.helper ];
          editor.resources.state.data = ".local/share/sample";
          helper.resources.needs = [ "catalog/search" ];
          search.resources.offers."catalog/search" = 5000;
        };
        external.mobile.use = [ yen.aspects.helper ];
        host.catalog.use = [ yen.aspects.search ];
      };
    })
  ];
  plan = assert fixture.yen.ok; resolve fixture.resourceFacts;
  inherit (plan) nodes;
  check = node:
    let state = builtins.head node.state; edge = builtins.head node.outgoing;
    in state.user == "lee" && state.owner == "lee" && state.path == ".local/share/sample" &&
      edge.consumer.user == "lee" && edge.requestedBy == "aspect:helper" &&
      edge.offeredBy == "aspect:search" && builtins.elem edge nodes.catalog.incoming;
in
assert nodes.child.parent == "box" && nodes.box.guests == [ "child" ];
assert check nodes.child && check nodes.box && builtins.length nodes.catalog.incoming == 3;
assert !(nodes ? mobile) && (builtins.head plan.external.mobile.outgoing).consumer.node == "mobile";
true
