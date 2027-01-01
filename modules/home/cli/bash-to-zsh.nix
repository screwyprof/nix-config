{
  # The node and the cages log in to bash, and devbox's security floor carries no user preferences. So zsh comes from the
  # user profile and bash execs it for INTERACTIVE shells only: scripts, `ssh <host> <cmd>` and the session rail stay on bash.
  flake.modules.homeManager.cli-bash-to-zsh = {
    programs.bash = {
      enable = true;
      # bash only springboards to zsh, so completion is never used — and the default sources it unguarded, which errors on
      # nixpkgs' minimal bash.
      enableCompletion = false;
      initExtra = ''
        # Not for `bash -ic <command>`, and not for a bash opened from zsh. SHLVL is 1 in a fresh
        # session, whose parent can also be zsh (`devbox ssh` run from one).
        if [[ $- == *i* && -z ''${BASH_EXECUTION_STRING-} ]] && command -v zsh > /dev/null &&
          [[ $SHLVL == 1 || $(command cat "/proc/$PPID/comm" 2> /dev/null) != zsh ]]; then
          exec zsh -l
        fi
      '';
    };
  };
}
