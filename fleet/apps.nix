_: {
  yen.aspects = {
    terminal = {
      resources.state = {
        history = ".local/share/atuin";
        jump = ".local/share/zoxide";
        direnv = ".local/share/direnv";
        ssh = ".ssh";
        projects = "Projects";
      };
      nixos.home-manager.users.cloover = import ../home/terminal.nix;
    };
    editor.nixos.home-manager.users.cloover = { pkgs, ... }: {
      home.packages = with pkgs; [ nil nixfmt ];
      programs.zed-editor = {
        enable = true;
        userSettings = {
          auto_update = false;
          telemetry = { diagnostics = false; metrics = false; };
          disable_ai = true;
          languages.Nix = {
            language_servers = [ "nil" "!nixd" ];
            formatter.external.command = "${pkgs.nixfmt}/bin/nixfmt";
          };
          lsp.nil.binary.path = "${pkgs.nil}/bin/nil";
        };
      };
    };
    browser = {
      resources.state.profiles = ".local/share/helium";
      nixos.home-manager.users.cloover = { pkgs, ... }: {
        home.packages = [ (import ../packages/helium.nix { inherit pkgs; }) ];
      };
    };
    vault = {
      resources.state = {
        notes = { path = "Documents/Vault"; dataset = "notes/vault"; sync = "rw"; };
        revisions = ".local/share/vault-git";
        obsidian = ".config/obsidian";
        sync = ".local/state/syncthing";
      };
      nixos.home-manager.users.cloover = import ../home/vault.nix;
    };
    proton = {
      resources.state = {
        pass = ".local/share/proton/pass";
        mail = ".local/share/proton/mail";
        authenticator = ".local/share/me.proton.authenticator";
        preferences = ".config/me.proton.authenticator";
      };
      nixos.home-manager.users.cloover = { config, pkgs, ... }:
        let link = target: config.lib.file.mkOutOfStoreSymlink
          "${config.home.homeDirectory}/.local/share/proton/${target}";
        in {
          xdg.configFile = {
            "Proton Pass".source = link "pass";
            "Proton Mail".source = link "mail";
          };
          home.packages = with pkgs; [ proton-pass proton-vpn protonmail-desktop proton-authenticator ];
        };
    };
    communication = {
      resources.state = { contacts = ".config/valent"; matrix = ".config/tesseract"; };
      nixos.home-manager.users.cloover = { pkgs, ... }: {
        home.packages = [ (import ../packages/extras.nix pkgs).matrix pkgs.localsend pkgs.valent ];
      };
    };
    creative = {
      resources.state = { orca = ".config/OrcaSlicer"; prints = "Prints"; };
      nixos.home-manager.users.cloover = { pkgs, ... }: {
        home.packages = with pkgs; [
          euro-office-desktopeditors orca-slicer swayimg (import ../packages/extras.nix pkgs).resin
        ];
        programs.mpv = {
          enable = true;
          scripts = [ pkgs.mpvScripts.uosc ];
          config = { profile = "high-quality"; osc = false; };
        };
      };
    };
    gaming = {
      resources.state.steam = ".local/share/Steam";
      nixos = { pkgs, ... }: {
        programs = {
          steam = {
            enable = true;
            gamescopeSession.enable = false;
            extraCompatPackages = [ pkgs.proton-ge-bin ];
          };
          gamemode.enable = true;
        };
      };
    };
  };
}
