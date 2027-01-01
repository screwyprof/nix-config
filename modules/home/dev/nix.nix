{ inputs, ... }:
{
  flake.modules.homeManager.dev-nix =
    { pkgs, lib, ... }:
    {
      # nix-index is useless without a database, and building one takes very long.
      imports = [ inputs.nix-index-database.homeModules.nix-index ];

      home.packages =
        with pkgs;
        [
          cachix
          # For a .nix file opened outside a project's shell: VS Code's Nix settings name these two.
          nixd
          nixfmt
          nix-flake-update
          nix-prefetch-git
          flake-checker
        ]
        ++ lib.optional stdenv.hostPlatform.isDarwin nix-upgrade;

      programs.nix-index.enable = true;

      programs.zsh = {
        initContent = lib.mkAfter ''
          # A bare `nix-update` also moves a separate dev lock, which nothing else would.
          function nix-update() {
            nix-flake-update "$@" || return
            if [[ $# -eq 0 && -f dev/flake.nix ]]; then
              nix-flake-update --flake ./dev
            fi
          }

          function dev() {
            local shell="$1"
            shift
            local flake_ref
            if [[ -n "''${NIX_DEVX:-}" ]]; then
              flake_ref="path:$NIX_DEVX?dir=shells/$shell"
            else
              flake_ref="path:${inputs.nix-devx}?dir=shells/$shell"
            fi
            if [ $# -eq 0 ]; then
              nix develop "$flake_ref" --no-write-lock-file
            else
              nix develop "$flake_ref" --no-write-lock-file --command "$@"
            fi
          }
        '';

        shellAliases = {
          nix-check = "nix flake check";
          nix-fmt = "nix fmt";
          nix-check-flake = "flake-checker";
          nix-update-nixpkgs = "nix-update nixpkgs";
          nix-cleanup = "sudo -H nix-collect-garbage --delete-older-than 7d && sudo -H nix store optimise";
          nix-store-size = "du -sh /nix/store";
        }
        // (
          if pkgs.stdenv.hostPlatform.isDarwin then
            {
              # `--sudo` builds as you and activates as root, without passing your environment on.
              nix-rebuild-host = "darwin-rebuild switch --sudo --flake '.#macbook'";
            }
          else
            { }
        );
      };
    };
}
