{ inputs, self, ... }:
let
  inherit (inputs.nixpkgs) lib;
in
{
  flake.overlays.default = lib.composeManyExtensions [
    (final: _: {
      alias-teacher = final.callPackage ../../pkgs/alias-teacher { };
      zim-plugins = final.callPackage ../../pkgs/zim-plugins { };
    })
    (
      final: prev:
      lib.optionalAttrs prev.stdenv.hostPlatform.isDarwin {
        mysides = final.callPackage ../../pkgs/mysides { };
        nix-upgrade = final.callPackage ../../pkgs/nix-upgrade { };
      }
    )
  ];

  perSystem =
    { system, pkgs, ... }:
    {
      _module.args.pkgs = import inputs.nixpkgs {
        inherit system;
        overlays = [ self.overlays.default ];
        config.allowUnfree = true;
      };

      packages = {
        inherit (pkgs) alias-teacher;
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        inherit (pkgs) mysides nix-upgrade;
      };
    };
}
