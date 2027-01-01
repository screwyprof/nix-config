# Updates the locks, tries them on this Mac, and pushes them once you say they work. Anything else undoes it all.
locks=(flake.lock dev/flake.lock)
log=$HOME/nix-upgrade.log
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

on_main() {
  [[ $(git branch --show-current) == main ]]
}

all_pushed() {
  [[ $(git rev-parse HEAD) == $(git rev-parse '@{upstream}') ]]
}

vscode_version() {
  nix eval --raw '.#darwinConfigurations.macbook.config.home-manager.users.happygopher.programs.vscode.package.version'
}

vscode_note() {
  [[ -n $vscode_waits ]] || return 0
  cat << 'NOTE'

A new VS Code is out, so nix-devx stays as it is, Claude included. VS Code goes to this Mac last, or the projects
would download its server. If you skipped a VS Code release, read docs/DECISIONS.md, 015, first. Otherwise, from here,
and stop if a step fails:
  nix-flake-update nix-devx && git commit -m "chore: update nix-devx" flake.lock && git push &&
    sha=$(git rev-parse HEAD) && (cd ~ && devbox vm apply --operator-flake "github:screwyprof/nix-config/$sha")
  devbox down <project> && devbox up <project>    # each one you open in VS Code
  nix-rebuild-host
NOTE
}

cd "$(git rev-parse --show-toplevel)"
on_main || stop "switch to main first"
[[ -z $(git status --porcelain --untracked-files=no) ]] || stop "commit or stash your changes first"
git pull --ff-only --quiet
all_pushed || stop "push your commits first"

old=$(readlink "$profile") # system-<generation>-link
[[ $old =~ ^system-([0-9]+)-link$ ]] || stop "cannot tell which system generation is in use: $profile is $old"
# Not `--rollback`: that is the generation before, which may be an upgrade you refused.
go_back=(darwin-rebuild --switch-generation "${BASH_REMATCH[1]}" --sudo)

undo() {
  # Neither a failing step, a second Ctrl-C nor a closed terminal may stop this halfway.
  set +e
  trap "" INT HUP TERM PIPE
  echo "Putting the old locks back."
  git restore -- "${locks[@]}" || echo "That failed. Run: git restore ${locks[*]}" >&2
  # A failed switch may already have changed the profile.
  if [[ $(readlink "$profile") != "$old" ]]; then
    echo "Going back to the previous system. Its messages go to $log"
    # Not to the terminal: once that is gone, the first message of the activation would fail and end it.
    "${go_back[@]}" > "$log" 2>&1 || echo "That failed, see $log. Run: ${go_back[*]}" >&2
  fi
}
trap undo EXIT

vscode_waits=
vscode=$(vscode_version)
nix-flake-update
new_vscode=$(vscode_version)
if [[ $new_vscode != "$vscode" ]]; then
  vscode_waits=yes
  git restore -- flake.lock
  inputs=$(jq -r '.nodes.root.inputs | keys[] | select(. != "nix-devx")' flake.lock)
  mapfile -t inputs <<< "$inputs"
  nix-flake-update "${inputs[@]}"
fi
nix-flake-update --flake ./dev
if git diff --quiet -- "${locks[@]}"; then
  trap - EXIT
  echo "Nothing to install."
  vscode_note
  exit 0
fi

nix flake check
# The Mac cannot build the Linux homes, but it can find the errors in their configuration.
for home in devbox-cage devbox-host; do
  nix eval --raw ".#homeConfigurations.$home.activationPackage.drvPath" > /dev/null
done
new=$(nix build --no-link --print-out-paths '.#darwinConfigurations.macbook.system')

nix store diff-closures "$profile" "$new"
ask "Install this?" || exit 1
darwin-rebuild switch --sudo --flake '.#macbook'
ask "Look around in a new terminal. Does it work? 'y' commits and pushes the locks" || exit 1
trap - EXIT

by_hand="The new system stays installed. Commit and push ${locks[*]} on main yourself"
# You may have worked in this checkout since the first question.
{ on_main && all_pushed; } || stop "main is not as it was. $by_hand"
# The commit hook needs the dev shell's tools: the cleanup of the store deletes the ones it was installed with.
nix develop --command git commit --quiet --message "chore: update the locks" -- "${locks[@]}" || stop "the commit failed. $by_hand"
git push --quiet origin main || stop "the push failed. The new system stays installed. Run: git push origin main"
echo "Pushed. For the node, when it suits you:"
echo "  (cd ~ && devbox vm apply --operator-flake github:screwyprof/nix-config/$(git rev-parse HEAD))"
vscode_note
