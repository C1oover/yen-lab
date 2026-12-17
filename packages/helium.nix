# Repackage the upstream Linux build. Never turn off Chromium's sandbox.
{ pkgs }:
let
  inherit (pkgs) lib;
  browser = pkgs.stdenv.mkDerivation rec {
    pname = "helium";
    version = "0.23.3.1";
    src = pkgs.fetchurl {
      url = "https://github.com/imputnet/helium-linux/releases/download/${version}/helium-${version}-x86_64_linux.tar.xz";
      hash = "sha256-5mQ6FRkuT1RaXUVuHw4eP/dw+DWGSoMYbkTNUmvtQmM=";
    };
    nativeBuildInputs = [ pkgs.autoPatchelfHook pkgs.makeWrapper ];
    buildInputs = with pkgs; [
      stdenv.cc.cc.lib gtk3 glib nss nspr dbus cups libdrm mesa alsa-lib
      libxkbcommon libX11 libXcomposite libXdamage libXext libXfixes libXrandr libxcb
      libgbm libGL vulkan-loader libva libpulseaudio libnotify wayland
    ];
    runtimeDependencies = with pkgs; [ gtk3 libGL libva libpulseaudio wayland vulkan-loader ];
    installPhase = ''
      mkdir -p "$out/lib/helium" "$out/bin"
      # GTK desktop, no optional Qt shims or webdriver.
      rm -f libqt*_shim.so chromedriver
      cp -a . "$out/lib/helium/"
      makeWrapper "$out/lib/helium/helium" "$out/bin/engine" \
        --prefix LD_LIBRARY_PATH : "$out/lib/helium"
      install -Dm644 product_logo_256.png "$out/share/icons/hicolor/256x256/apps/helium.png"
    '';
  };
  slots = builtins.attrNames labels;
  launcher = pkgs.writeShellApplication {
    name = "helium";
    text = ''
      profile=01
      if [[ "''${1:-}" == --space=* ]]; then
        profile="''${1#--space=}"
        shift
      fi
      case "$profile" in
        ${lib.concatStringsSep "|" slots}) ;;
        *) echo "Unknown Helium workspace" >&2; exit 64 ;;
      esac
      for arg in "$@"; do
        case "$arg" in
          https://*|http://*|file://*|about:blank) ;;
          *) echo "Use a URL or --space=01 through 08 or admin" >&2; exit 64 ;;
        esac
      done
      umask 077
      dir="$HOME/.local/share/helium/$profile"
      mkdir -p "$dir"
      extra=()
      if [[ "$profile" == admin ]]; then extra+=(--disable-extensions); fi
      exec ${browser}/bin/engine --user-data-dir="$dir" --no-first-run \
        --class="helium-$profile" "''${extra[@]}" "$@"
    '';
  };
  labels = {
    "01" = "Personal";
    "02" = "Work";
    "03" = "Media";
    "04" = "Machine Learning";
    "05" = "Projects";
    "06" = "IT";
    "07" = "Stuff";
    "08" = "Google and Discord";
    admin = "Administration";
  };
  entry = key: pkgs.makeDesktopItem {
    name = "helium-${key}";
    desktopName = "Helium · ${labels.${key}}";
    exec = "${launcher}/bin/helium --space=${key} %U";
    icon = "helium";
    categories = [ "Network" "WebBrowser" ];
    mimeTypes = lib.optionals (key == "01") [ "text/html" "x-scheme-handler/http" "x-scheme-handler/https" ];
  };
in pkgs.symlinkJoin {
  name = "helium-spaces-${browser.version}";
  paths = [ launcher ] ++ map entry slots;
  postBuild = ''
    ln -s ${browser}/share/icons "$out/share/icons"
  '';
  passthru = { inherit browser slots; };
}
