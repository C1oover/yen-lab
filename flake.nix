{
  description = "Independent synthetic workspace using Yen resources";
  inputs = {
    resources.url = "git+file:///home/dev/yen-resources?rev=3a0280ac4fcba835af5c56e8db2fd878e28c79af";
    age = { url = "github:ryantm/agenix/5e5b88a0c8e56f291a108c2fe9934054d9745b2e"; inputs.nixpkgs.follows = "nixpkgs"; };
    rekey = { url = "github:oddlama/agenix-rekey/87e5d5f2ca5de294eb5386c2773b94d58ec9773b"; flake = false; };
    awl = { url = "github:C1oover/anywherelanix/c2b7101d84638f53131fa02157c6146b59c284a7"; inputs.nixpkgs.follows = "nixpkgs"; };
    micro = { url = "github:microvm-nix/microvm.nix/430a46d03ef15f1b8b715fafa85f21847960b783"; flake = false; };
    yen.follows = "resources/yen";
    yen-std.follows = "resources/yen-std";
    nixpkgs.follows = "resources/nixpkgs";
    preservation.follows = "resources/preservation";
  };
  outputs = inputs:
    let
      inherit (inputs) resources yen nixpkgs;
      std = inputs.yen-std;
      workspace = yen.mkFlake { inherit std; inherit (resources) yenModules; } ./modules;
      plan = assert workspace.yen.ok; resources.lib.resolve workspace.resourceFacts;
      fleet = import ./fleet.nix inputs;
      systems = import ./systems.nix { inherit inputs fleet; };
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    in {
      inherit plan;
      checks.x86_64-linux.appliance = import ./appliance-test.nix { inherit inputs pkgs; guest = systems.home-assistant; };
      checks.x86_64-linux.mesh = import ./mesh-test.nix { inherit inputs pkgs fleet; };
      fleet = fleet.plan;
      labSystems = systems;
      systemDrvs = builtins.mapAttrs (_: s: s.config.system.build.toplevel.drvPath) systems;
      runners = builtins.mapAttrs (_: s: s.config.microvm.declaredRunner)
        (nixpkgs.lib.filterAttrs (n: _: fleet.plan.nodes.${n}.parent != null) systems);
      checks.x86_64-linux.workspace = import ./test.nix {
        inherit pkgs plan;
        modules = workspace.modules.desk ++ [
          inputs.preservation.nixosModules.default
          (import ./desk.nix { inherit resources; node = plan.nodes.desk; })
        ];
      };
    };
}
