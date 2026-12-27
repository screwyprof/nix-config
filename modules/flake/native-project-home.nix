{ config, ... }:
{
  # A NATIVE devbox project's home, for its session flake to extend: `devbox-host` with another `homeDirectory`, so it
  # IS the operator's environment rather than a second copy of it. The CONFIG, not the activationPackage, because the
  # project adds its own extensions and settings.
  #
  # Per project because `home-files` is not relocatable: `.zshenv` and `.config/zsh/*` bake the home path. A function
  # because the set of native projects is runtime state on the node.
  flake.lib.nativeProjectHomeConfig =
    { project }:
    config.flake.homeConfigurations."devbox-host".extendModules {
      modules = [
        {
          # The login home's extensions suit the operator's own repos. A project declares what it is written in.
          _module.args.placeVscodeExtensions = false;
          imports = [ config.flake.modules.homeManager.happygopher-vscode-taste ];
        }
        (
          { lib, ... }:
          {
            home.homeDirectory = lib.mkForce "/work/projects/${project}/home";
          }
        )
      ];
    };
}
