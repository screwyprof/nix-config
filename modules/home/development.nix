{ config, ... }:
{
  flake.modules.homeManager.development = {
    imports = with config.flake.modules.homeManager; [
      dev-git
      dev-go-telemetry
      dev-nix
      dev-direnv
      dev-vscode
      dev-claude
      dev-lima
      dev-devbox-client
    ];
  };
}
