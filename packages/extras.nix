pkgs: {
  matrix = pkgs.appimageTools.wrapType2 {
    pname = "tesseract-matrix";
    version = "0.9.10";
    src = pkgs.fetchurl {
      url = "https://github.com/surakin/tesseract/releases/download/v0.9.10/Tesseract-x86_64.AppImage";
      hash = "sha256-djEdabjH6KlSeolo3A7JyU5sCfsXpctYXXtwdAj6/DA=";
    };
  };
  # Manual per-user install only, after runtime and permission review.
  resin = pkgs.writeShellApplication {
    name = "install-dragonfruit";
    runtimeInputs = [ pkgs.flatpak ];
    text = ''
      exec flatpak install --user --bundle ${pkgs.fetchurl {
        url = "https://github.com/Open-Resin-Alliance/DragonFruit/releases/download/v0.2.3/dragonfruit-0.2.3-x86_64.flatpak";
        hash = "sha256-obq6H6Uf/z/myQGnLXiTwrzT4XzRVSOuY8t4GQSzBsY=";
      }}
    '';
  };
}
