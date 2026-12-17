{
  description = "Independent synthetic workspace using Yen resources";
  inputs = {
    resources.url = "git+file:///home/dev/yen-resources?rev=e810a57bbd305a20e2eb42b180c5f6e32d0b9286";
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
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    in {
      inherit plan;
      checks.x86_64-linux.workspace = import ./test.nix {
        inherit pkgs plan;
        modules = workspace.modules.desk ++ [
          inputs.preservation.nixosModules.default
          (import ./desk.nix { inherit resources; node = plan.nodes.desk; })
        ];
      };
    };
}
