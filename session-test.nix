# Boot the selected desktop modules without a mesh, disks or physical hardware.
{ inputs, fleet, pkgs }:
let
  # Niri deliberately rejects a software EGL device on its direct DRM backend.
  # Run the same compositor and KDL nested on a private headless display.
  session = pkgs.writeShellScript "nested-session" ''
    set -eu
    export XDG_CURRENT_DESKTOP=niri XDG_SESSION_TYPE=wayland
    ${pkgs.weston}/bin/weston --backend=headless --renderer=pixman --socket=outer --no-config --idle-time=0 &
    for _ in {1..100}; do test ! -S "$XDG_RUNTIME_DIR/outer" || break; sleep .1; done
    test -S "$XDG_RUNTIME_DIR/outer"
    export WAYLAND_DISPLAY=outer
    exec niri -c /etc/niri/config.kdl -- ${pkgs.writeShellScript "import-session" ''
      systemctl --user import-environment WAYLAND_DISPLAY NIRI_SOCKET XDG_CURRENT_DESKTOP XDG_SESSION_TYPE
      systemctl --user start nested-niri.target
    ''}
  '';
  foreign = pkgs.runCommand "foreign-hello" { nativeBuildInputs = [ pkgs.patchelf ]; } ''
    cp ${pkgs.hello}/bin/hello "$out"
    chmod u+w "$out"
    patchelf --set-interpreter /lib64/ld-linux-x86-64.so.2 --remove-rpath "$out"
  '';
  exercise = pkgs.writeText "desktop-smoke.zsh" ''
    set -eu
    cd "$HOME"
    ${foreign} | grep -Fx "Hello, world!"
    test -r .config/dms/config.d/50-colors.json
    test -r .config/xdg-desktop-portal-termfilechooser/config
    test -r .config/zed/settings.json
    test -r .config/zsh/.zshrc
    test -e .config/ghostty/config
    mkdir -p Projects/demo
    cd Projects/demo
    print 'A local note' > note.md
    fd note | grep note.md
    rg -F 'local note' note.md
    rga -F 'local note' note.md
    print -l alpha beta | fzf --filter beta | grep -Fx beta
    bat --plain --paging=never note.md | grep -F 'local note'
    eza -1 | grep note.md
    git init -q
    git add note.md
    git diff --cached | delta --paging=never > diff.txt
    grep -q 'local note' diff.txt
    zoxide add "$PWD"
    zoxide query demo | grep '/Projects/demo'
    yazi --version
    carapace --version
    starship --version
    atuin --version
    direnv version
    printf '{a=1;}\n' | nixfmt | grep 'a = 1;'
    mpv --no-video --ao=null --frames=1 'av://lavfi:sine=frequency=440:duration=1'
  '';
in pkgs.testers.runNixOSTest {
  name = "yen-desktop-session";
  node.pkgsReadOnly = false;
  nodes.desktop = { lib, ... }: {
    imports = fleet.modules.artemis ++ [
      inputs.home-manager.nixosModules.home-manager
      inputs.stylix.nixosModules.stylix
    ];
    system.stateVersion = "26.11";
    virtualisation = {
      cores = 4;
      memorySize = 5120;
      vlans = [];
      qemu = {
        networkingOptions = lib.mkForce [];
        options = [ "-vga none" "-device virtio-vga" ];
      };
    };
    boot.kernelModules = [ "virtio_gpu" ];
    # One disposable session. The real greetd configuration still requires login.
    services.greetd.settings.initial_session = {
      user = "cloover";
      command = toString session;
    };
    networking.networkmanager.enable = lib.mkForce false;
    environment.sessionVariables.LIBGL_ALWAYS_SOFTWARE = "1";
    systemd = {
      user.targets.nested-niri = {
        description = "Nested Niri test session";
        bindsTo = [ "graphical-session.target" ];
        after = [ "graphical-session-pre.target" ];
      };
      services.greetd = {
        after = [ "home-manager-cloover.service" ];
        requires = [ "home-manager-cloover.service" ];
      };
      tmpfiles.rules = [
        "d /home/cloover/Documents 0700 cloover users -"
        "d /home/cloover/Documents/Vault 0700 cloover users -"
      ];
    };
  };
  testScript = ''
    from datetime import timedelta
    desktop.start()
    desktop.wait_for_unit("home-manager-cloover.service")
    desktop.succeed("su - cloover -c 'zsh -il ${exercise}'", timeout=timedelta(seconds=90))
    desktop.wait_for_unit("greetd.service")
    def session(cmd: str) -> str:
        return "su - cloover -c 'export XDG_RUNTIME_DIR=/run/user/$(id -u); export NIRI_SOCKET=$(ls $XDG_RUNTIME_DIR/niri*.sock | head -1); " + cmd + "'"
    desktop.wait_until_succeeds(session("niri msg outputs | grep -i output"), timeout=timedelta(seconds=50))
    desktop.wait_until_succeeds(session("systemctl --user is-active dms.service"), timeout=timedelta(seconds=45))
    desktop.succeed(session("niri msg action spawn -- ghostty -e yazi"))
    desktop.wait_until_succeeds(session("niri msg windows | grep -i ghostty"), timeout=timedelta(seconds=35))
    desktop.wait_until_succeeds("pgrep -u cloover -x yazi", timeout=timedelta(seconds=10))
    desktop.shutdown()
  '';
}
