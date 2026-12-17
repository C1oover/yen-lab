{ yen, ... }: {
  yen = {
    user.cloover.use = with yen.aspects; [
      account terminal editor browser vault proton communication creative gaming
    ];
    aspects = {
      account = {
        resources = {
          home = "granular";
          state = {
            keyrings = ".local/share/keyrings";
            shell = ".config/dms";
            session = ".local/state/dms";
            flatpak = ".local/share/flatpak";
          };
        };
        nixos = { pkgs, ... }: {
          users.users.cloover = {
            isNormalUser = true;
            extraGroups = [ "wheel" "video" "networkmanager" ];
            homeMode = "0700";
            shell = pkgs.zsh;
          };
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            users.cloover = import ../home/session.nix;
          };
        };
      };
      desktop = {
        resources = {
          root = "reset";
          site = "lab";
          state = {
            bluetooth = "/var/lib/bluetooth";
            connections = "/etc/NetworkManager/system-connections";
            flatpaks = "/var/lib/flatpak";
          };
        };
        nixos = { pkgs, lib, ... }: {
          imports = [ ../boxes.nix ];
          nixpkgs.config.allowUnfree = true;
          programs = {
            niri.enable = true;
            dux-shell.enable = true;
            zsh.enable = true;
            nix-ld.enable = true;
          };
          stylix = {
            enable = true;
            autoEnable = false;
            base16Scheme = "${pkgs.base16-schemes}/share/themes/rose-pine.yaml";
            polarity = "dark";
            fonts.monospace = { package = pkgs.nerd-fonts.jetbrains-mono; name = "JetBrainsMono Nerd Font"; };
          };
          environment = {
            systemPackages = [ pkgs.xwayland-satellite ];
            sessionVariables.NIRI_CONFIG = "/etc/niri/config.kdl";
            etc."dms/cli-policy.json".text = builtins.toJSON {
              disable_lock_ipc_unlock = true;
              disable_custom_lock_pam = true;
              lock_settings = {
                acLockTimeout = 300;
                batteryLockTimeout = 300;
                loginctlLockIntegration = true;
                lockBeforeSuspend = true;
              };
            };
            etc."niri/config.kdl".text = ''
              include "outputs.kdl"
              binds {
                Mod+Return { spawn "ghostty"; }
                Mod+Space { spawn "dms" "ipc" "call" "spotlight" "toggle"; }
                Mod+L { spawn "dms" "ipc" "call" "lock" "lock"; }
                Mod+E { spawn "ghostty" "-e" "yazi"; }
                Mod+B { spawn "helium"; }
                Mod+N { spawn "dms" "ipc" "call" "notifications" "toggle"; }
                Mod+Left { focus-column-left; }
                Mod+Right { focus-column-right; }
                Mod+Up { focus-workspace-up; }
                Mod+Down { focus-workspace-down; }
                Mod+F { maximize-column; }
                Mod+Shift+F { fullscreen-window; }
                XF86AudioRaiseVolume { spawn "dms" "ipc" "call" "audio" "increment" "3"; }
                XF86AudioLowerVolume { spawn "dms" "ipc" "call" "audio" "decrement" "3"; }
                XF86AudioMute { spawn "dms" "ipc" "call" "audio" "mute"; }
                XF86MonBrightnessUp { spawn "dms" "ipc" "call" "brightness" "increment" "5"; }
                XF86MonBrightnessDown { spawn "dms" "ipc" "call" "brightness" "decrement" "5"; }
                Mod+Q { close-window; }
                Mod+Shift+E { quit; }
              }
            '';
          };
          xdg.portal = {
            enable = true;
            extraPortals = [ pkgs.xdg-desktop-portal-termfilechooser ];
            config.niri."org.freedesktop.impl.portal.FileChooser" = lib.mkForce [ "termfilechooser" ];
          };
          services = {
            greetd = {
              enable = true;
              settings.default_session.command = "${pkgs.tuigreet}/bin/tuigreet --cmd niri-session";
            };
            gnome.gnome-keyring.enable = true;
            flatpak.enable = true;
            printing.enable = true;
            pipewire = { enable = true; pulse.enable = true; };
          };
          security = {
            rtkit.enable = true;
            pam.services.greetd.enableGnomeKeyring = true;
          };
          hardware.bluetooth.enable = true;
          networking.networkmanager.enable = true;
        };
      };
    };
  };
}
