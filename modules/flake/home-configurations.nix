{
  config,
  inputs,
  lib,
  withSystem,
  ...
}:
let
  inherit (config.flake.modules) homeManager;
in
{
  # STANDALONE targets: neither surface has a host configuration here to hang `home-manager.users` off
  # — the node's NixOS config lives in the devbox repo, and a cage's closure is built by devbox — so
  # each home is built and activated on its own.
  #
  # A module `devbox-cage@<project>` gives that project's cage a home of its own: `devbox-cage` plus the module.
  # `devbox up` looks for that name first. `devbox-native@<project>` gets an entry too, so that
  # `nix-upgrade` checks it.
  flake.homeConfigurations =
    lib.genAttrs
      (
        [
          "devbox-cage"
          "devbox-host"
        ]
        ++ lib.filter (lib.hasPrefix "devbox-cage@") (lib.attrNames homeManager)
      )
      (
        name:
        inputs.home-manager.lib.homeManagerConfiguration {
          pkgs = withSystem "aarch64-linux" ({ pkgs, ... }: pkgs);
          modules = [
            # Same option-providing modules the darwin host injects: zimfw-nix DEFINES the `programs.zsh.zimfw`
            # options the cli modules set, and nix-themes supplies the prompt (powerlevel10k and its config).
            inputs.zimfw-nix.homeManagerModules.default
            inputs.nix-themes.homeManagerModules.default
            homeManager.${name}
          ]
          ++ lib.optional (lib.hasPrefix "devbox-cage@" name) homeManager.devbox-cage;
        }
      )
    // lib.genAttrs (lib.filter (lib.hasPrefix "devbox-native@") (lib.attrNames homeManager)) (
      name: config.flake.lib.nativeProjectHomeConfig { project = lib.removePrefix "devbox-native@" name; }
    );
}
