{ inputs, self, ... }:
let
  inherit (inputs.nixpkgs) lib;
in
{
  flake.overlays.default = lib.composeManyExtensions [
    (final: _: {
      alias-teacher = final.callPackage ../../pkgs/alias-teacher { };
      nix-flake-update = final.callPackage ../../pkgs/nix-flake-update { };
      zim-plugins = final.callPackage ../../pkgs/zim-plugins { };
    })
    (
      final: prev:
      lib.optionalAttrs prev.stdenv.hostPlatform.isDarwin {
        mysides = final.callPackage ../../pkgs/mysides { };
        nix-upgrade = final.callPackage ../../pkgs/nix-upgrade { };
        # The prompt's gitstatus does not build with clang 23. Remove once this is in nixpkgs-unstable:
        # https://github.com/NixOS/nixpkgs/pull/609150
        gitstatus = prev.gitstatus.override {
          callPackage =
            file: args:
            (prev.callPackage file args).overrideAttrs (old: {
              env = (old.env or { }) // {
                NIX_CFLAGS_COMPILE = "${old.env.NIX_CFLAGS_COMPILE or ""} -Wno-error=incompatible-pointer-types";
              };
            });
        };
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
