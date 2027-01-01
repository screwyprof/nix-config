{ writeShellApplication }:

writeShellApplication {
  name = "nix-flake-update";
  text = ''
    # Without a login, GitHub answers 60 requests an hour. Only this command gets the token: a variable in the shell
    # would hand it to every program, and a Nix setting would put it in the store, where everyone can read it.
    if token=$(gh auth token 2> /dev/null); then
      export NIX_CONFIG="''${NIX_CONFIG:-}
    extra-access-tokens = github.com=$token"
    fi
    exec nix flake update "$@"
  '';
}
