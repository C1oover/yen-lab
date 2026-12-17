{ pkgs, ... }: {
  virtualisation.podman.enable = true;
  # Integration inside Distrobox assumes a trusted image. Give it its own UID.
  users.users.boxdev = {
    isNormalUser = true;
    home = "/persist/boxdev";
    homeMode = "0700";
    packages = [
      pkgs.distrobox
      (pkgs.writeShellApplication {
        name = "dev-box";
        runtimeInputs = [ pkgs.distrobox pkgs.podman ];
        text = ''
          [[ $(id -un) == boxdev && $HOME == /persist/boxdev ]]
          if [[ $# != 2 || ! $1 =~ ^[a-z][a-z0-9-]*$ || ! $2 =~ ^[a-z0-9./_-]+@sha256:[a-f0-9]{64}$ ]]; then
            echo "usage: dev-box name registry/image@sha256:digest" >&2
            exit 64
          fi
          umask 077
          mkdir -p "$HOME/boxes/$1"
          exec distrobox create --unshare-all --home "$HOME/boxes/$1" --name "$1" --image "$2"
        '';
      })
    ];
  };
}
