{ yen, std, instances, resolve, pkgs }:
let
  fixture = count:
    let
      f = yen.mkFlake { inherit std instances count; } [
        ./fixtures/replicas.nix
        ./fixtures/nodes.nix
      ];
    in assert f.yen.ok; {
      inherit (f) testNodes;
      inherit (resolve f.resourceFacts) nodes;
    };
  fleet = fixture 20;
  replicas = builtins.removeAttrs fleet.nodes [ "controller" ];
  test = name: import ./instances-vm.nix {
    inherit pkgs replicas;
    modules = fleet.testNodes.${name}.imports;
  };
  first = test "replica-1";
in {
  integration = import ./instances.nix {
    inherit yen std resolve replicas;
    edges = fleet.nodes.controller.outgoing;
    expanded = (fixture 21).nodes;
  };
  # Selecting either instance must give the same entire boot test derivation.
  instances = assert first.drvPath == (test "replica-20").drvPath; first;
}
