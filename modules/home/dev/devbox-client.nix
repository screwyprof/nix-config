{ inputs, ... }:
{
  # `devbox` with the source it was built from, so `devbox vm apply` works from any folder. That source is a private
  # repo: never push this package to a public cache.
  flake.modules.homeManager.dev-devbox-client =
    { pkgs, ... }:
    {
      home.packages = [ inputs.devbox.packages.${pkgs.stdenv.hostPlatform.system}.client ];
    };
}
