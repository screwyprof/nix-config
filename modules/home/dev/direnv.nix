{
  flake.modules.homeManager.dev-direnv =
    { lib, pkgs, ... }:
    {
      programs = {
        direnv = {
          enable = true;
          enableZshIntegration = false; # will be handled by zim
          nix-direnv.enable = true;
          config.global.load_dotenv = true;
        };

        zsh.zimfw = {
          zmodules = lib.mkOrder 200 [
            {
              cachedInit = [
                "${pkgs.direnv}/bin/direnv"
                "hook"
                "zsh"
              ];
            }
          ];
          initAfterZim = ''
            if [[ -z ''${NO_COLOR} && ''${+DIRENV_LOG_FORMAT} -eq 0 ]] export DIRENV_LOG_FORMAT=$'\E[2mdirenv: %s\E[0m'
          '';
        };

        # Load the directory's env BEFORE p10k's instant prompt (cli-zsh, mkBefore = 500): output here is allowed,
        # while the hook's `direnv: loading …` at the first prompt trips p10k's console-output warning. The hook
        # (zim) then finds the env loaded and stays quiet. p10k's documented recipe for direnv, with two guards:
        # not for `zsh -i -c` (tools: no prompt follows, so the hook never loaded the env there either), and a
        # Ctrl-C during a slow `use flake` skips only this load — unguarded it aborts the rest of .zshrc.
        zsh.initContent = lib.mkOrder 400 ''
          if (( ''${+commands[direnv]} )) && [[ -z $ZSH_EXECUTION_STRING ]]; then
            () {
              setopt local_traps
              trap 'print -u2 "direnv: interrupted, env not loaded"; return 130' INT
              emulate zsh -c "$(direnv export zsh)"
            }
          fi
        '';
      };
    };
}
