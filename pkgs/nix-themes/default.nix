{ lib, ... }:
{
  imports = [
    ./programs/bat/dracula
    ./programs/iterm2
    ./programs/zsh
    ./programs/zsh/dracula
  ];

  options.colorScheme = lib.mkOption {
    type = lib.types.attrs;
    default = import ./schemes/base24-dracula.nix;
    description = "The palette every themed program reads.";
  };
}
