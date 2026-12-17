{ pkgs, ... }: {
  home.stateVersion = "26.11";
  stylix.targets = {
    ghostty.enable = true;
    bat.enable = true;
    btop.enable = true;
  };
  xdg = {
    enable = true;
    # Dux may sample its wallpaper, but cannot rewrite Stylix-owned apps.
    configFile."dms/config.d/50-colors.json".text = builtins.toJSON {
      runDmsMatugenTemplates = false;
      runUserMatugenTemplates = false;
    };
    configFile."xdg-desktop-portal-termfilechooser/config".text = ''
      [filechooser]
      cmd=${pkgs.xdg-desktop-portal-termfilechooser}/share/xdg-desktop-portal-termfilechooser/yazi-wrapper.sh
      default_dir=$HOME
      env=TERMCMD=ghostty -e
      open_mode=suggested
      save_mode=suggested
    '';
    mimeApps = {
      enable = true;
      defaultApplications = {
        "text/html" = [ "helium-01.desktop" ];
        "x-scheme-handler/http" = [ "helium-01.desktop" ];
        "x-scheme-handler/https" = [ "helium-01.desktop" ];
        "inode/directory" = [ "yazi.desktop" ];
      };
    };
  };
}
