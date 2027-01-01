{ writeShellApplication }:

writeShellApplication {
  name = "nix-flake-update";
  text = ''
    # Without a login, GitHub answers 60 requests an hour. Only this command and what it starts get the token: a variable
    # in the shell would hand it to every program, and a Nix setting would put it in the store, where everyone can read it.
    if ! token=$(gh auth token --hostname github.com 2> /dev/null); then
      exec nix flake update "$@"
    fi
    NIX_CONFIG="''${NIX_CONFIG:-}
    extra-access-tokens = github.com=$token" nix flake update "$@" || {
      status=$?
      gh auth status --hostname github.com > /dev/null 2>&1 ||
        echo "GitHub refuses your login. Run: gh auth login" >&2
      exit "$status"
    }
  '';
}
