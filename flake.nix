{
  description = "Yen resources — local state and service plans";
  inputs = {
    yen.url = "github:vic/yen/eeaf17e73672bb7f92147fa57696b474ec17bf3d";
    yen-std.url = "github:vic/yen/eeaf17e73672bb7f92147fa57696b474ec17bf3d?dir=std";
    nixpkgs.url = "https://releases.nixos.org/nixpkgs/nixpkgs-27.05pre1143038.082643466abd/nixexprs.tar.zst";
    preservation.url = "github:nix-community/preservation/00be7f7dd1a11ae0605386f2272288de7cf33abe";
  };

  outputs = inputs:
    let
      inherit (inputs) yen nixpkgs;
      std = inputs.yen-std;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      evaluated = yen.mkFlake { inherit inputs std; } ./example;
      resolve = import ./default.nix;
      fleet = import ./tests/fleet.nix { inherit yen std resolve pkgs; };
      project = import ./adapters/preservation.nix;
      plan = assert evaluated.yen.ok; resolve evaluated.resourceFacts;
      tests = import ./tests/default.nix;
      integration =
        assert yen.rev == std.rev && yen.narHash == std.narHash;
        assert fleet.integration;
        import ./tests/yen.nix { inherit yen std resolve plan; };
      # Keep the forced results as inspectable evidence for these synthetic fixtures.
      check = name: passed: report:
        assert builtins.deepSeq report (passed == true);
        pkgs.writeText "yen-resources-${name}.json" (builtins.toJSON report);
    in {
      lib = {
        inherit resolve;
        preservation = project;
        bcachefs = import ./adapters/bcachefs-module.nix;
        experimental = {
          awl = import ./adapters/awl.nix;
          syncthing = import ./adapters/syncthing.nix;
          tls = import ./adapters/tls.nix;
          restic = import ./adapters/restic.nix;
        };
      };
      yenModules.resources = import ./adapters/yen.nix;
      inherit plan tests integration;
      checks.x86_64-linux = {
        pure = check "pure" (tests != {} && builtins.all (v: v == true) (builtins.attrValues tests)) tests;
        yen = check "yen" integration { inherit integration plan; };
        inherit (fleet) instances;
        builders = import ./tests/builders.nix { inherit pkgs yen std; };
        reset = import ./tests/reset.nix { inherit pkgs resolve project; inherit (inputs) preservation; };
        service = import ./tests/service.nix { inherit pkgs plan resolve; facts = evaluated.resourceFacts; };
        storage = import ./tests/storage.nix { inherit pkgs resolve; };
        sync = import ./tests/syncthing.nix { inherit pkgs resolve; };
        backup = import ./tests/backup.nix { inherit pkgs resolve project; };
      };
      devShells.x86_64-linux.default = pkgs.mkShellNoCC {
        packages = with pkgs; [ git jq nixfmt deadnix statix ];
      };
    };
}
