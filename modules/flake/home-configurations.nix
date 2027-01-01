{
  config,
  inputs,
  lib,
  withSystem,
  ...
}:
{
  # STANDALONE targets: neither surface has a host configuration here to hang `home-manager.users` off
  # — the node's NixOS config lives in the devbox repo, and a cage's closure is built by devbox — so
  # each home is built and activated on its own.
  flake.homeConfigurations = lib.genAttrs [ "devbox-cage" "devbox-host" ] (
    name:
    inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = withSystem "aarch64-linux" ({ pkgs, ... }: pkgs);
      modules = [
        # Same option-providing modules the darwin host injects: zimfw-nix DEFINES the `programs.zsh.zimfw`
        # options the cli modules set, and nix-themes supplies the prompt (powerlevel10k and its config).
        inputs.zimfw-nix.homeManagerModules.default
        inputs.nix-themes.homeManagerModules.default
        config.flake.modules.homeManager.${name}
      ];
    }
  );
}
