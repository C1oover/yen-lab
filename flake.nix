{
  description = "Yen resources — local state and service plans";
  inputs.yen.url = "github:vic/yen/eeaf17e73672bb7f92147fa57696b474ec17bf3d";
  inputs.yen-std.url = "github:vic/yen/eeaf17e73672bb7f92147fa57696b474ec17bf3d?dir=std";
  inputs.nixpkgs.url = "https://releases.nixos.org/nixpkgs/nixpkgs-27.05pre1143038.082643466abd/nixexprs.tar.zst";
  inputs.preservation.url = "github:nix-community/preservation/00be7f7dd1a11ae0605386f2272288de7cf33abe";

  outputs = inputs:
    let
      inherit (inputs) yen nixpkgs;
      std = inputs.yen-std;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      evaluated = yen.mkFlake { inherit inputs std; } ./example;
      resolve = import ./default.nix;
      project = import ./adapters/preservation.nix;
      plan = assert evaluated.yen.ok; resolve evaluated.resourceFacts;
      tests = import ./tests/default.nix;
      integration =
        assert yen.rev == std.rev && yen.narHash == std.narHash;
        import ./tests/yen.nix { inherit yen std resolve plan; };
      check = name: result:
        assert builtins.deepSeq result (result == true);
        pkgs.runCommand "yen-resources-${name}" {} "touch $out";
    in {
      lib = { inherit resolve; preservation = project; };
      yenModules.resources = import ./adapters/yen.nix;
      inherit plan tests integration;
      checks.x86_64-linux = {
        pure = check "pure" (tests != {} && builtins.all (v: v == true) (builtins.attrValues tests));
        yen = check "yen" integration;
        reset = import ./tests/reset.nix { inherit pkgs resolve project; inherit (inputs) preservation; };
        service = import ./tests/service.nix { inherit pkgs plan resolve; facts = evaluated.resourceFacts; };
        storage = import ./tests/storage.nix { inherit pkgs resolve; };
        backup = import ./tests/backup.nix { inherit pkgs resolve project; };
      };
      devShells.x86_64-linux.default = pkgs.mkShellNoCC {
        packages = with pkgs; [ git jq nixfmt deadnix statix ];
      };
    };
}
