{
  # Runs the devbox VM (`devbox vm …` drives `limactl`). Containers run inside devbox, so the Mac has no engine or client.
  flake.modules.homeManager.dev-lima =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.lima ];
      # `devbox` itself is installed with `nix profile` (README), so a new version needs no system rebuild. `--refresh`
      # because nix may otherwise reuse the `main` it saw up to an hour ago.
      programs.zsh.shellAliases.devbox-update = "nix profile upgrade --refresh client && devbox vm apply";
    };
}
