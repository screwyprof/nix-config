{ config, lib, ... }:
let
  inherit (config.colorScheme) palette;
in
{
  programs.zsh.initContent = lib.mkAfter ''
    # iTerm2's own colour codes. Not for `zsh -ic <command>`: that is how tools read output. Not `-t 1`: p10k's
    # instant prompt redirects stdout to a file at this point, in every shell but the very first.
    if [[ -n "$ITERM_SESSION_ID" && -z "$ZSH_EXECUTION_STRING" ]]; then
      printf "\033]P0${palette.ansiBlack}\033\\" # black
      printf "\033]P1${palette.ansiRed}\033\\" # red
      printf "\033]P2${palette.ansiGreen}\033\\" # green
      printf "\033]P3${palette.ansiYellow}\033\\" # yellow
      printf "\033]P4${palette.ansiBlue}\033\\" # blue
      printf "\033]P5${palette.ansiMagenta}\033\\" # magenta
      printf "\033]P6${palette.ansiCyan}\033\\" # cyan
      printf "\033]P7${palette.ansiWhite}\033\\" # white
      printf "\033]P8${palette.ansiBrightBlack}\033\\" # bright black
      printf "\033]P9${palette.ansiBrightRed}\033\\" # bright red
      printf "\033]Pa${palette.ansiBrightGreen}\033\\" # bright green
      printf "\033]Pb${palette.ansiBrightYellow}\033\\" # bright yellow
      printf "\033]Pc${palette.ansiBrightBlue}\033\\" # bright blue
      printf "\033]Pd${palette.ansiBrightMagenta}\033\\" # bright magenta
      printf "\033]Pe${palette.ansiBrightCyan}\033\\" # bright cyan
      printf "\033]Pf${palette.ansiBrightWhite}\033\\" # bright white
      printf "\033]Pg${palette.base05}\033\\" # foreground
      printf "\033]Ph${palette.base00}\033\\" # background
      printf "\033]Pl${palette.base05}\033\\" # cursor
      printf "\033]Pj${palette.base02}\033\\" # selection color
      printf "\033]Pk${palette.base05}\033\\" # selected text
      printf "\033]Pi${palette.base05}\033\\" # bold
      printf "\033]Pm${palette.base00}\033\\" # cursor text
    fi
  '';
}
