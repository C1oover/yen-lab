{
  description = "Independent synthetic workspace using Yen resources";
  inputs = {
    resources.url = "github:C1oover/yen-lab/7b60a5b6dd4cfe5e468afdff1e400b0287b4e6c0";
    age = { url = "github:ryantm/agenix/5e5b88a0c8e56f291a108c2fe9934054d9745b2e"; inputs.nixpkgs.follows = "nixpkgs"; };
    rekey = { url = "github:oddlama/agenix-rekey/87e5d5f2ca5de294eb5386c2773b94d58ec9773b"; flake = false; };
    awl = { url = "github:C1oover/anywherelanix/c2b7101d84638f53131fa02157c6146b59c284a7"; inputs.nixpkgs.follows = "nixpkgs"; };
    micro = { url = "github:microvm-nix/microvm.nix/430a46d03ef15f1b8b715fafa85f21847960b783"; flake = false; };
    foundry = { url = "github:reckenrode/nix-foundryvtt/f20f57bb17e9b98e54cffa1f63f1dacc018d5eda"; flake = false; };
    strata = { url = "github:Nymphlet/strata-nix/68df9044722034c6b1d9810b0b717badbe2b9b48"; flake = false; };
    engine = { url = "github:Nymphlet/Strata/f67e91332eb84cd21720c3e1cc38ef252864c3b7"; flake = false; };
    llama = { url = "github:ggml-org/llama.cpp/3cf03257f219afbe7334045ff7c6a06ac68c627d"; flake = false; };
    home-manager = {
      url = "github:nix-community/home-manager/e101d9a9c6366e12006d2e540d8491b6396fe568";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    stylix = {
      url = "github:nix-community/stylix/e58bc9045048a20e8e69198b698924c3eac045e5";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    lanzaboote = {
      url = "github:nix-community/lanzaboote/69c7f74b872aae4f360bdd0050106e0fddfed7aa";
      inputs.nixpkgs.follows = "nixpkgs";
    };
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
      mkFleet = import ./fleet.nix inputs;
      fleet = mkFleet [];
      media = mkFleet [ ./media.nix ];
      profiles = import ./profiles.nix { inherit inputs systems; };
      derivations = builtins.mapAttrs (_: s: s.config.system.build.toplevel.drvPath);
      systems = import ./systems.nix { inherit inputs fleet; };
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    in {
      inherit plan;
      packages.x86_64-linux = (import ./packages/extras.nix pkgs) // {
        helium = import ./packages/helium.nix { inherit pkgs; };
      };
      devShells.x86_64-linux.default = pkgs.mkShellNoCC {
        packages = with pkgs; [
          deadnix nix-init nix-inspect nix-tree nix-update nurl statix vulnix nixpkgs-review nixfmt
        ];
      };
      fleet = fleet.plan;
      labSystems = systems;
      systemDrvs = derivations systems;
      profileDrvs = derivations profiles;
      mediaPlan = media.plan;
      runners = builtins.mapAttrs (_: s: s.config.microvm.declaredRunner)
        (nixpkgs.lib.filterAttrs (n: _: fleet.plan.nodes.${n}.parent != null) systems);
      checks.x86_64-linux = {
        sshPolicy = import ./ssh-proof.nix { inherit inputs pkgs fleet mkFleet; };
        session = import ./session-test.nix { inherit inputs pkgs fleet; };
        displayPatches = import ./patch-test.nix { inherit pkgs; };
        home = import ./home-test.nix { inherit inputs pkgs fleet; system = systems.artemis; };
        browser = import ./browser-test.nix { inherit pkgs; };
        appliance = import ./appliance-test.nix { inherit inputs pkgs; guest = systems.home-assistant; };
        mesh = import ./mesh-test.nix { inherit inputs pkgs fleet; };
        fleet = import ./fleet-test.nix {
          inherit pkgs systems fleet media;
          drvs = derivations (systems // profiles);
        };
        workspace = import ./test.nix {
          inherit pkgs plan;
          modules = workspace.modules.desk ++ [
            inputs.preservation.nixosModules.default
            (import ./desk.nix { inherit resources; node = plan.nodes.desk; })
          ];
        };
      };
    };
}
