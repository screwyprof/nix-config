{
  # Runs the devbox VM (`devbox vm …` drives `limactl`). Containers run inside devbox, so the Mac has no engine or client.
  flake.modules.homeManager.dev-lima =
    { pkgs, ... }:
    {
      home.packages = [
        pkgs.lima
        # `devbox` itself is installed with `nix profile` (README), so a new version needs no system rebuild.
        (pkgs.writeShellApplication {
          name = "devbox-update";
          text = ''
            # Without `--refresh` nix may reuse the `main` it saw up to an hour ago.
            nix profile upgrade --refresh client
            # Root's cleanup does not reach the old versions in here.
            nix profile wipe-history --older-than 30d
            # At the root of a devbox checkout, `vm apply` would deploy that checkout.
            cd ~
            # The full path: a `client` that is not installed is only a warning above, and must not deploy another devbox.
            ~/.local/state/nix/profile/bin/devbox vm apply
          '';
        })
      ];
    };
}
