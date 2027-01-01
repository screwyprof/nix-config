{ config, ... }:
let
  inherit (config.flake.lib) zimfwModule;
in
{
  flake.modules.homeManager.cli-zsh =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      zim = zimfwModule pkgs;
    in
    {
      home = {
        sessionVariables = {
          NOSYSZSHRC = "1";

          YSU_MODE = "ALL"; # or "BESTMATCH"
          YSU_HARDCORE = "1";
          YSU_MESSAGE_POSITION = "after";

        };

        packages = with pkgs; [
          procs
          duf
          dust
          htop
          ripgrep
          shellcheck
        ];
      };

      programs.zsh = {
        enable = true;
        dotDir = "${config.xdg.configHome}/zsh";

        defaultKeymap = "emacs";

        history = {
          size = 20000;
          path = "${config.xdg.stateHome}/zsh/.zsh_history";
          ignoreAllDups = true;
          expireDuplicatesFirst = true;
          extended = true;
        };

        sessionVariables = {
          ZSH_CACHE_DIR = "${config.xdg.cacheHome}/zsh";
          ZSH_STATE_DIR = "${config.xdg.stateHome}/zsh";
        };

        zimfw = {
          enable = true;
          zimDir = "$HOME/.config/zsh/.zim";
          zimConfig = "$HOME/.config/zsh/.zimrc";
          # zimfw/environment sets SAVEHIST=10000, after home-manager's own line.
          initAfterZim = "SAVEHIST=${toString config.programs.zsh.history.save}";
          zmodules = lib.mkMerge [
            # Early modules (environment, input, etc.)
            (lib.mkOrder 100 [
              (zim "zimfw/environment")
              (zim "zimfw/input")
              #"zimfw/termtitle"
              (zim "zimfw/utility")
              #"zimfw/magic-enter"
            ])

            # # Core functionality modules
            (lib.mkOrder 200 [
              #"zimfw/fzf"
              (zim "zimfw/git")
              #"zimfw/homebrew"
            ])

            # Plugin modules
            (lib.mkOrder 300 [
              "${pkgs.alias-teacher}/share/zsh/plugins/alias-teacher --source alias-teacher.plugin.zsh"
            ])

            # Completion modules
            (lib.mkOrder 500 [
              "${pkgs.zsh-completions}/share/zsh/site-functions --fpath ."
              "${pkgs.zim-plugins}/share/zsh/plugins/zim-plugins --source completion.zsh"
            ])

            # Syntax highlighting (must be last)
            (lib.mkOrder 900 [
              "${pkgs.zsh-fast-syntax-highlighting}/share/zsh/plugins/fast-syntax-highlighting --source fast-syntax-highlighting.plugin.zsh"
              "${pkgs.zsh-history-substring-search}/share/zsh-history-substring-search --source zsh-history-substring-search.zsh"
              "${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions --source zsh-autosuggestions.zsh"
            ])
          ];

          # Keybindings provided by zimfw/input + emacs keymap (bindkey -e):
          #   History:    Up/Down/^P/^N  → history-substring-search (zimfw/input deferred precmd)
          #   Navigation: Home/End       → beginning/end-of-line    (zimfw/input via terminfo)
          #               ^A/^E          → beginning/end-of-line    (emacs keymap)
          #   Words:      Ctrl+Left/Right → backward/forward-word   (zimfw/input, 5 escape seqs)
          #               ^[b/^[f (Alt+b/f) → backward/forward-word (emacs keymap)
        };

        initContent = lib.mkBefore ''
          if [[ -r "''${XDG_CACHE_HOME:-''$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh" ]]; then
            source "''${XDG_CACHE_HOME:-''$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh"
          fi

          # Disable zsh built-in log command to allow macOS log tool
          disable log

          # Disable paste highlight flash (breaks syntax highlighting)
          zle_highlight+=(paste:none)
        '';
      };
    };
}
