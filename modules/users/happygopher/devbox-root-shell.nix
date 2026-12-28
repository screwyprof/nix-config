{
  # `root`: a root shell on the node with this home's tools, which `sudo su` does not have.
  # The store path, not ~/.nix-profile: root must not follow a link that a program running as you can change.
  # __NIXOS_SET_ENVIRONMENT_DONE stops /etc/bashrc from resetting PATH.
  flake.modules.homeManager.devbox-root-shell =
    { config, ... }:
    {
      programs.zsh.shellAliases.root =
        "sudo env __NIXOS_SET_ENVIRONMENT_DONE=1 EDITOR=vim VISUAL=vim "
        + "PATH=${config.home.path}/bin:/run/wrappers/bin:/run/current-system/sw/bin bash";
    };
}
