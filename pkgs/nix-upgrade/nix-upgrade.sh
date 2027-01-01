# Updates the locks, tries them on this Mac, and pushes them once you say they work. Anything else undoes it all.
locks=(flake.lock dev/flake.lock)
profile=${NIX_UPGRADE_PROFILE:-/nix/var/nix/profiles/system}

ask() {
  local answer
  read -rp "$1 [y/N] " answer
  [[ $answer == [yY]* ]]
}

stop() {
  echo "nix-upgrade: $1" >&2
  exit 1
}

cd "$(git rev-parse --show-toplevel)"
[[ $(git branch --show-current) == main ]] || stop "switch to main first"
[[ -z $(git status --porcelain --untracked-files=no) ]] || stop "commit or stash your changes first"
git pull --ff-only --quiet
[[ $(git rev-parse HEAD) == $(git rev-parse '@{upstream}') ]] || stop "push your commits first"

old=$(readlink -f "$profile")

undo() {
  echo "Putting the old locks back."
  git restore -- "${locks[@]}"
  # A failed switch may already have changed the profile.
  if [[ $(readlink -f "$profile") != "$old" ]]; then
    echo "Going back to the previous system."
    darwin-rebuild --rollback --sudo
  fi
}
trap undo EXIT

nix flake update
nix flake update --flake ./dev
if git diff --quiet -- "${locks[@]}"; then
  trap - EXIT
  echo "Everything is up to date."
  exit 0
fi

nix flake check
# The Mac cannot build the Linux homes, but it can find the errors in their configuration.
for home in devbox-cage devbox-host; do
  nix eval --raw ".#homeConfigurations.$home.activationPackage.drvPath" > /dev/null
done
new=$(nix build --no-link --print-out-paths '.#darwinConfigurations.macbook.system')

if [[ $new == "$old" ]]; then
  echo "Nothing changes on this Mac."
  ask "Commit and push the new locks?" || exit 1
else
  nix store diff-closures "$old" "$new"
  ask "Install this?" || exit 1
  darwin-rebuild switch --sudo --flake '.#macbook'
  ask "Look around in a new terminal. Does it work? 'y' commits and pushes the locks" || exit 1
fi
trap - EXIT

git commit --quiet --message "chore: update the locks" -- "${locks[@]}"
git push --quiet origin main
echo "Pushed. For the node, when it suits you:"
echo "  cd ~ && devbox vm apply --operator-flake github:screwyprof/nix-config/$(git rev-parse HEAD)"
