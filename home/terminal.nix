{ pkgs, ... }: {
  home.packages = with pkgs; [
    ripgrep ripgrep-all fd aria2 rsync wget rclone nh nix-output-monitor
    comma nix-index television navi unzip jq wl-clipboard
  ];
  programs = {
    ghostty.enable = true;
    zsh = {
      enable = true;
      enableCompletion = true;
      autosuggestion.enable = true;
      syntaxHighlighting.enable = true;
      plugins = [{
        name = "fzf-tab";
        src = pkgs.zsh-fzf-tab;
        file = "share/fzf-tab/fzf-tab.plugin.zsh";
      }];
      shellAliases = { ll = "eza -lah --git"; cat = "bat --paging=never"; };
    };
    carapace.enable = true;
    starship = {
      enable = true;
      settings = { add_newline = false; format = "$directory$git_branch$git_status$character"; };
    };
    atuin = {
      enable = true;
      settings = { auto_sync = false; update_check = false; };
    };
    zoxide.enable = true;
    fzf = { enable = true; historyWidget.zsh.command = ""; };
    bat.enable = true;
    eza.enable = true;
    btop.enable = true;
    direnv = { enable = true; nix-direnv.enable = true; };
    git.enable = true;
    delta = { enable = true; enableGitIntegration = true; };
    tealdeer.enable = true;
    yazi.enable = true;
  };
}
