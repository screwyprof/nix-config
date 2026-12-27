{ inputs, ... }:
{
  flake.modules.homeManager.dev-nix =
    { pkgs, lib, ... }:
    {
      home.packages = with pkgs; [
        cachix
        # For a .nix file opened outside a project's shell: VS Code's Nix settings name these two.
        nixd
        nixfmt
        nix-prefetch-github
        nix-prefetch-git
        flake-checker
      ];

      programs.nix-index = {
        enable = true;
        enableZshIntegration = true;
      };

      programs.zsh = {
        initContent = lib.mkAfter ''
          function nix-rebuild() {
            if [[ "$(uname)" == "Darwin" ]]; then
              sudo --preserve-env darwin-rebuild switch --flake ".#$1"
            else
              nixos-rebuild switch --flake ".#$1"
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
          nix-update = "nix flake update";
          nix-update-nixpkgs = "nix flake update nixpkgs";
          nix-cleanup = "sudo -H nix-collect-garbage --delete-older-than 7d && sudo -H nix store optimise";
          nix-store-size = "du -sh /nix/store";
        }
        // (
          if pkgs.stdenv.hostPlatform.isDarwin then
            {
              nix-rebuild-host = "nix-rebuild macbook";
            }
          else
            { }
        );
      };
    };
}
