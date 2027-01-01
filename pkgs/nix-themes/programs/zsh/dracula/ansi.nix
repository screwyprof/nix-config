{ config, lib, ... }:
let
  inherit (config.colorScheme) palette;
in
{
  programs.zsh.initContent = lib.mkAfter ''
    # Dracula: the 16 colours, then foreground, background and cursor. Not for `zsh -c`, see iterm2.
    if [[ -z "$ZSH_EXECUTION_STRING" ]]; then
      printf "\033]4;0;#${palette.base00};1;#${palette.base08};2;#${palette.base0B};3;#${palette.base0A};4;#${palette.base0D};5;#${palette.base0E};6;#${palette.base0C};7;#${palette.base05};8;#${palette.base03};9;#${palette.base08};10;#${palette.base0B};11;#${palette.base0A};12;#${palette.base0D};13;#${palette.base0E};14;#${palette.base0C};15;#${palette.base07}\007"
      printf "\033]10;#${palette.base05};#${palette.base00};#${palette.base05}\007"  # foreground;background;cursor
      printf "\033]17;#${palette.base02}\007"  # selection background
      printf "\033]19;#${palette.base05}\007"  # selected text
      printf "\033]5;0;#${palette.base05}\007" # bold text
    fi
  '';
}
