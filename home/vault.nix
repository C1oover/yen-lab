{ pkgs, ... }: {
  programs.obsidian = {
    enable = true;
    cli.enable = true;
    vaults.Vault.target = "Documents/Vault";
  };
  # Keep Git metadata private to each replica, outside Syncthing's tree.
  home.packages = [
    (pkgs.writeShellApplication {
      name = "vault-git";
      runtimeInputs = [ pkgs.git ];
      text = ''
        umask 077
        cd "$HOME/Documents/Vault"
        export GIT_DIR="$HOME/.local/share/vault-git"
        export GIT_WORK_TREE="$PWD"
        exec git "$@"
      '';
    })
  ];
}
