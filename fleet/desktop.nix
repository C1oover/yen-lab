{ yen, ... }: {
  yen = {
    user.cloover.use = [ yen.aspects.shell yen.aspects.fish yen.aspects.editor ];
    aspects.shell = {
      resources = {
        home = "granular";
        state = { terminal = ".config/ghostty"; compositor = ".config/niri"; notes = "Documents"; };
      };
      nixos = { pkgs, ... }: {
        users.users.cloover = {
          isNormalUser = true;
          extraGroups = [ "wheel" "video" "networkmanager" ];
          shell = pkgs.fish;
          packages = with pkgs; [ ghostty zed-editor obsidian git ];
        };
      };
    };
    aspects.desktop = {
      resources = { root = "reset"; site = "lab"; };
      nixos = {
        nixpkgs.config.allowUnfree = true;
        programs.niri.enable = true;
        networking.networkmanager.enable = true;
        security.rtkit.enable = true;
        services.pipewire = { enable = true; pulse.enable = true; };
        hardware.cpu.intel.updateMicrocode = true;
        boot.supportedFilesystems = [ "bcachefs" ];
      };
    };
  };
}
