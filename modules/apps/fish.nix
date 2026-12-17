_: {
  yen.aspects.fish = {
    nixos.programs.fish.enable = true;
    resources.state = {
      history = ".local/share/fish";
      settings = ".config/fish";
    };
  };
}
