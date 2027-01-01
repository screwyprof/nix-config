{ config, inputs, ... }:
{
  # The operator's home INSIDE a cage — one per project. The unix user is `dev`, the person is not.
  #
  # Dotfiles, identity, the VS Code SERVER — and the project's extensions when it is handed some.
  #
  flake.modules.homeManager.devbox-cage =
    { pkgs, ... }:
    {
      imports = with config.flake.modules.homeManager; [
        inputs.nix-devx.homeModules.editors-vscode
        happygopher-vscode-taste
        happygopher-identity
        dev-direnv # loads the project devshell on cd — why anything else is on PATH
        dev-git
        dev-go-telemetry
        dev-git-https-remotes
        # UX only — the cage's container capability supplies `docker`/`docker-compose` itself, as a
        # wrapper over rootless podman. Adding `pkgs.docker` would put a second client
        # earlier on PATH with no daemon behind it.
        dev-containers-shell
        core-vim
        cli-bash-to-zsh
        cli-bat
        cli-eza
        cli-fzf
        cli-moor
        cli-zoxide
        cli-zsh
      ];

      # Always `dev` at `/home/dev`, whichever project: identity lives in the bind mounts, not the user.
      home = {
        username = "dev";
        homeDirectory = "/home/dev";
        stateVersion = "24.11";
        # The server for the Mac's VS Code, which would otherwise download ~635MB into this cage's home. devbox places it on
        # every cage `up`.
        file = inputs.nix-devx.lib.vscodeServerFiles pkgs;
      };

      programs.home-manager.enable = true;
    };
}
