{ inputs, ... }:
{
  flake.modules.homeManager.dev-claude =
    {
      config,
      pkgs,
      ...
    }:
    let
      # The token reaches `claude` and its children only, never the login environment.
      claude = inputs.nix-devx.lib.mkClaude {
        inherit pkgs;
        tokenFile = config.sops.secrets.claude_oauth_token.path;
      };
    in
    {
      sops.secrets.claude_oauth_token = {
        key = "anthropic/oath2_token";
        mode = "0400";
      };

      home = {
        packages = [ claude ];
        sessionPath = [ "$HOME/.local/bin" ];
        file.".local/bin/claude" = {
          source = "${claude}/bin/claude";
          force = true;
        };
      };
    };
}
