{ inputs, ... }:
{
  flake.modules.homeManager.dev-claude =
    {
      config,
      pkgs,
      lib,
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
        activation.claudeStableLink = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          mkdir -p $HOME/.local/bin
          rm -f $HOME/.local/bin/claude
          ln -s ${claude}/bin/claude $HOME/.local/bin/claude
        '';
      };
    };
}
