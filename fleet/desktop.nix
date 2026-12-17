{ yen, ... }: {
  yen = {
    user.cloover.use = [ yen.aspects.shell yen.aspects.fish yen.aspects.editor yen.aspects.tools ];
    aspects = {
      shell = {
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
      tools.nixos = { pkgs, ... }: {
        users.users.cloover.packages = with pkgs; [
          rclone ripgrep-all rsync wget nh deadnix nix-init nix-inspect nix-output-monitor
          nixpkgs-review nix-tree nix-update nurl statix vulnix spotify-player
        ];
      };
      desktop = {
        resources = { root = "reset"; site = "lab"; };
        nixos = {
          nixpkgs.config.allowUnfree = true;
          programs.niri.enable = true;
          environment.sessionVariables.NIRI_CONFIG = "/etc/niri/config.kdl";
          environment.etc."niri/config.kdl".text = ''
            include "outputs.kdl"
            binds {
              Mod+Return { spawn "ghostty"; }
              Mod+Q { close-window; }
              Mod+Shift+E { quit; }
            }
          '';
          services.printing.enable = true;
          hardware.bluetooth.enable = true;
          networking.networkmanager.enable = true;
          security.rtkit.enable = true;
          services.pipewire = { enable = true; pulse.enable = true; };
          hardware.cpu.intel.updateMicrocode = true;
          boot.supportedFilesystems = [ "bcachefs" ];
        };
      };
    };
  };
}
