{
  # Runs the devbox VM (`devbox vm …` drives `limactl`). Containers run inside devbox, so the Mac has no engine or client.
  flake.modules.homeManager.dev-lima =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.lima ];
    };
}
