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

      pre-commit.settings = {
        src = inputs.nix-filter.lib.filter {
          root = self;
          include = [
            (inputs.nix-filter.lib.matchExt "nix")
            "flake.lock"
          ];
          exclude = [
            ".direnv"
            ".git"
            "result"
          ];
        };
      };

      # Evaluation only (no build): surfaces the Mac's assertions and eval errors in `nix flake check`.
      checks.macbook-evaluates = pkgs.runCommand "macbook-evaluates" {
        drv = builtins.unsafeDiscardStringContext self.darwinConfigurations.macbook.config.system.build.toplevel.drvPath;
      } "touch $out";

      devShells.default = pkgs.mkShell {
        inputsFrom = [ config.languages.nix.devShell ];
        buildInputs = [
          pkgs.pre-commit
          (pkgs.writeShellApplication {
            name = "vscode-pin";
            runtimeInputs = [
              pkgs.curl
              pkgs.jq
              pkgs.git
              config.treefmt.programs.nixfmt.package
            ];
            text = builtins.readFile ./vscode-pin.sh;
          })
        ]
        ++ config.pre-commit.settings.enabledPackages;
        shellHook = config.pre-commit.installationScript;
      };
    };
}
