{ yen, std, resolve, pkgs }:
let
  fixture = members:
    let f = yen.mkFlake { inherit std; } ([
      ./fixtures/replicas.nix
      ./fixtures/nodes.nix
    ] ++ members);
    in assert f.yen.ok; {
      inherit (f) testNodes;
      inherit (resolve f.resourceFacts) nodes;
    };
  both = fixture [ ./fixtures/east.nix ./fixtures/west.nix ];
  test = name: import ./instances-vm.nix {
    inherit pkgs;
    replicas = both.nodes;
    modules = both.testNodes.${name}.imports;
  };
  east = test "east";
in {
  integration =
    assert (fixture [ ./fixtures/east.nix ]).nodes == { inherit (both.nodes) east; };
    assert (builtins.head both.nodes.east.state).id != (builtins.head both.nodes.west.state).id;
    assert builtins.length both.nodes.east.offers == 1;
    import ./instances.nix { inherit yen std resolve; };
  instances = assert east.drvPath == (test "west").drvPath; east;
}
