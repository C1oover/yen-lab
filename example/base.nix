{ std, ... }: {
  imports = [ std.modules.all ../adapters/yen.nix ];
}
