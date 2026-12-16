{
  description = "Yen resources • planning example only";
  inputs.yen.url = "github:vic/yen";
  inputs.yen-std.url = "github:vic/yen?dir=std";
  outputs = inputs:
    let
      evaluated = inputs.yen.mkFlake { inherit inputs; std = inputs.yen-std; } ./example;
      resolve = import ./default.nix;
      plan = assert evaluated.yen.ok; resolve evaluated.resourceFacts;
    in {
      lib = { inherit resolve; };
      yenModules.resources = import ./adapters/yen.nix;
      inherit plan;
      tests = import ./tests/default.nix;
      integration =
        assert plan.nodes.worker.parent == "studio";
        assert plan.nodes.studio.guests == [ "worker" ];
        assert builtins.length plan.nodes.studio.incoming == 1;
        assert plan.nodes.studio.incoming == plan.nodes.worker.outgoing;
        assert builtins.length plan.nodes.studio.backups == 2;
        assert builtins.length plan.nodes.studio.state == 3;
        true;
    };
}
