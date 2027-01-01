{ inputs, self, ... }:
{
  imports = [
    inputs.treefmt-nix.flakeModule
    inputs.pre-commit-hooks.flakeModule
    inputs.nix-devx.flakeModules.languages-nix
  ];

  perSystem =
    { config, pkgs, ... }:
    {
      languages.nix = {
        enable = true;
        hooks = true;
        formatters = true;
      };

      treefmt = {
        projectRootFile = "flake.nix";
        settings.global.excludes = [
          ".direnv/*"
          ".git/*"
          "result*"
        ];
      };

      # Evaluation only (no build): surfaces the Mac's assertions and eval errors in `nix flake check`.
      checks.macbook-evaluates = pkgs.runCommand "macbook-evaluates" {
        drv = builtins.unsafeDiscardStringContext self.darwinConfigurations.macbook.config.system.build.toplevel.drvPath;
      } "touch $out";

      devShells.default = pkgs.mkShell {
        inputsFrom = [
          config.languages.nix.devShell
          config.pre-commit.devShell
        ];
      };
    };
}
