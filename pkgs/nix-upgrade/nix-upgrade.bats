#!/usr/bin/env bats
# git is real. `nix` and `darwin-rebuild` are stand-ins that note how they were called.

setup() {
    cd "$BATS_TEST_TMPDIR"
    export HOME=$PWD CALLS=$PWD/calls NIX_UPGRADE_PROFILE=$PWD/system FAIL=nothing ON_SWITCH=: ON_UNDO=: NEWEST=new
    export GIT_CONFIG_NOSYSTEM=1 PATH=$PWD/bin:$PATH
    git config --global user.name test
    git config --global user.email test@localhost
    git config --global init.defaultBranch main

    # Generation 1 is an upgrade that was refused, 2 is in use.
    mkdir bin refused-system old-system new-system
    ln -s refused-system system-1-link
    ln -s old-system system-2-link
    ln -s system-2-link system
    cat > bin/nix <<'SH'
#!/bin/sh
echo "$NIX_CONFIG" > "$HOME/nix-config"
case "$NIX_CONFIG" in
    *"extra-access-tokens = github.com=secret") echo "nix $* (logged in)" ;;
    *) echo "nix $*" ;;
esac >> "$CALLS"
if [ "$1 $2" = "develop --command" ]; then
    shift 2
    DEV_SHELL=yes exec "$@"
fi
case "$*" in
    "$FAIL"*) exit 1 ;;
    *vscode.package.version) grep -q broken flake.lock && exit 1; grep -o 'code [0-9]' flake.lock || echo code 1 ;;
    "flake update") echo "$NEWEST" > flake.lock ;;
    "flake update --flake ./dev") echo new > dev/flake.lock ;;
    "flake update "*) echo "$WITHOUT_VSCODE" > flake.lock ;;
    build*) echo "$HOME/new-system" ;;
esac
SH
    cat > bin/darwin-rebuild <<'SH'
#!/bin/sh
echo "darwin-rebuild $*" >> "$CALLS"
cd "$HOME" || exit
case "$1" in
    switch) ln -sfn new-system system-3-link; ln -sfn system-3-link system; [ "$FAIL" != switch ] && eval "$ON_SWITCH" ;;
    --switch-generation) eval "$ON_UNDO"; [ "$FAIL" != undo ] && ln -sfn "system-$2-link" system ;;
esac
SH
    cat > bin/gh <<'SH'
#!/bin/sh
case "$*" in
    "auth token --hostname github.com") [ "$FAIL" != login ] && echo secret ;;
    *) exit 1 ;;
esac
SH
    for name in devbox nix-rebuild-host; do
        printf '#!/bin/sh\necho "%s $* in $PWD" >> "$CALLS"\n' "$name" > "bin/$name"
    done
    chmod +x bin/*

    git init --quiet --bare upstream
    git clone --quiet upstream repo 2> /dev/null
    cd repo
    mkdir dev
    echo old | tee flake.lock > dev/flake.lock
    git add .
    git commit --quiet -m first
    git push --quiet origin main
}

upgrade() {
    run bash "$NIX_UPGRADE" <<< "$1"
}

# Runs the commands it printed, as they are, one after another.
follow_printed_commands() {
    : > "$CALLS"
    sed -n 's/<project>/one/g; /^  /p' <<< "$output" > ../printed
    source ../printed
}

system() {
    readlink "$HOME/$(readlink "$HOME/system")"
}

assert_undone() {
    [[ $status -ne 0 ]]
    [[ "$(cat flake.lock dev/flake.lock)" = $'old\nold' ]]
    [[ -z "$(git status --porcelain)" ]]
    [[ "$(git -C ../upstream log --format=%s main)" = first ]]
    [[ "$(system)" = old-system ]]
}

@test "two times yes checks, installs and pushes both locks" {
    upgrade $'y\ny'
    [[ $status -eq 0 ]]
    [[ "$(system)" = new-system ]]
    [[ "$(git -C ../upstream show main:flake.lock main:dev/flake.lock)" = $'new\nnew' ]]
    diff - "$CALLS" <<CALLS
nix eval --raw .#darwinConfigurations.macbook.config.home-manager.users.happygopher.programs.vscode.package.version
nix flake update (logged in)
nix eval --raw .#darwinConfigurations.macbook.config.home-manager.users.happygopher.programs.vscode.package.version
nix flake update --flake ./dev (logged in)
nix flake check
nix eval --raw .#homeConfigurations.devbox-cage.activationPackage.drvPath
nix eval --raw .#homeConfigurations.devbox-host.activationPackage.drvPath
nix build --no-link --print-out-paths .#darwinConfigurations.macbook.system
nix store diff-closures $HOME/system $HOME/new-system
darwin-rebuild switch --sudo --flake .#macbook
nix develop --command git commit --quiet --message chore: update the locks -- flake.lock dev/flake.lock
CALLS
}

@test "it commits where the commit hook finds its tools" {
    printf '#!/bin/sh\n[ "$DEV_SHELL" = yes ]\n' > .git/hooks/pre-commit
    chmod +x .git/hooks/pre-commit
    upgrade $'y\ny'
    [[ $status -eq 0 ]]
    [[ "$(git -C ../upstream show main:flake.lock)" = new ]]
}

@test "it also works without a GitHub login" {
    FAIL=login upgrade $'y\ny'
    [[ $status -eq 0 ]]
    ! grep -q "logged in" "$CALLS"
}

@test "the login is added to the Nix settings you already pass" {
    NIX_CONFIG='cores = 1' run nix-flake-update one
    [[ "$(cat ../nix-config)" = $'cores = 1\nextra-access-tokens = github.com=secret' ]]
}

@test "an update that fails with the login says what to do if GitHub refused it" {
    FAIL='flake update' run nix-flake-update
    [[ $status -eq 1 && "$output" = *"run: gh auth login"* ]]
}

@test "no, or just Enter, to installing undoes the locks and installs nothing" {
    for answer in n ''; do
        upgrade "$answer"
        assert_undone || { echo "not undone after '$answer'"; return 1; }
    done
    ! grep -q darwin-rebuild "$CALLS"
}

@test "no to 'does it work' goes back to the system in use before, not to an older one" {
    upgrade $'y\nn'
    assert_undone
}

@test "a failure at any step undoes everything" {
    for FAIL in "flake update --flake" "flake check" eval build "store diff" switch; do
        upgrade $'y\ny'
        assert_undone || { echo "not undone after: $FAIL"; return 1; }
    done
}

@test "a closed terminal at 'does it work' undoes everything" {
    mkfifo ../answers
    # Like the real activation, which ends when it cannot print.
    ON_UNDO='echo progress && echo problem >&2 || exit 1' bash "$NIX_UPGRADE" < ../answers >&- 2>&- 3>&- &
    exec 9> ../answers
    echo y >&9
    for _ in {1..100}; do
        [[ "$(system)" != new-system ]] || break
        sleep 0.1
    done
    [[ "$(system)" = new-system ]]
    sleep 0.5
    kill -HUP $!
    status=0
    wait $! || status=$?
    assert_undone
    [[ "$(cat ../nix-upgrade.log)" = $'progress\nproblem' ]]
}

@test "Ctrl-C or a closed terminal does not stop the undoing" {
    for signal in INT HUP TERM; do
        ON_UNDO="kill -$signal \$\$" upgrade $'y\nn'
        assert_undone || { echo "stopped by $signal"; return 1; }
    done
}

@test "the undoing goes on when what reads the output is gone" {
    export ON_UNDO='echo progress && echo problem >&2 || exit 1'
    { status=0; bash "$NIX_UPGRADE" <<< $'y\nn' 2>&1 || status=$?; echo "$status" > ../status; } | true
    status=$(cat ../status)
    assert_undone
}

@test "it does not start without knowing where to go back to" {
    ln -sfn old-system ../system
    upgrade $'y\ny'
    [[ $status -ne 0 && "$output" = *"cannot tell which system generation"* ]]
    [[ ! -e "$CALLS" ]]
}

@test "locks that cannot be put back do not keep the new system" {
    ON_SWITCH='touch repo/.git/index.lock' upgrade $'y\nn'
    [[ $status -ne 0 && "$(system)" = old-system ]]
    [[ "$output" = *"Run: git restore flake.lock dev/flake.lock"* ]]
}

@test "a failure that cannot be reported does not stop the undoing" {
    ON_SWITCH='touch repo/.git/index.lock' bash "$NIX_UPGRADE" <<< $'y\nn' 2>&- || true
    [[ "$(system)" = old-system ]]
}

@test "a system that cannot be put back is reported with the command for it" {
    FAIL=undo upgrade $'y\nn'
    [[ $status -ne 0 && "$(cat flake.lock)" = old ]]
    [[ "$output" = *"Run: darwin-rebuild --switch-generation 2 --sudo"* ]]
}

@test "after yes, a failed commit keeps the system and says what to do" {
    printf '#!/bin/sh\nexit 1\n' > .git/hooks/pre-commit
    chmod +x .git/hooks/pre-commit
    upgrade $'y\ny'
    [[ $status -ne 0 && "$(system)" = new-system && "$(cat flake.lock)" = new ]]
    [[ "$output" = *"Commit and push flake.lock dev/flake.lock on main yourself"* ]]
}

@test "after yes, a failed push keeps the commit and says what to do" {
    git remote set-url --push origin "$HOME/nowhere"
    upgrade $'y\ny'
    [[ $status -ne 0 && "$(system)" = new-system && "$(git show HEAD:flake.lock)" = new ]]
    [[ "$output" = *"Run: git push origin main"* ]]
}

@test "work done in the checkout during the questions is not pushed" {
    ON_SWITCH='cd repo && git commit --quiet --allow-empty -m mine' upgrade $'y\ny'
    [[ $status -ne 0 && "$output" = *"main is not as it was"* ]]
    [[ "$(git -C ../upstream log --format=%s main)" = first ]]
}

@test "a file edited during the questions is not committed" {
    echo text > notes
    git add notes
    git commit --quiet -m notes
    git push --quiet origin main
    ON_SWITCH='echo mine > repo/notes' upgrade $'y\ny'
    [[ $status -eq 0 && "$(git status --porcelain)" = " M notes" ]]
}

@test "a branch switched to during the questions gets no commit" {
    ON_SWITCH='cd repo && git switch --quiet --track -c other' upgrade $'y\ny'
    [[ $status -ne 0 && "$output" = *"main is not as it was"* ]]
    [[ "$(git log --format=%s)" = first ]]
}

@test "it starts from the newest main" {
    git clone --quiet ../upstream ../other
    git -C ../other commit --quiet --allow-empty -m second
    git -C ../other push --quiet origin main
    upgrade $'y\ny'
    [[ $status -eq 0 ]]
    [[ "$(git -C ../upstream log --format=%s main)" = $'chore: update the locks\nsecond\nfirst' ]]
}

@test "it touches nothing outside a clean, pushed main" {
    git switch --quiet -c other
    upgrade $'y\ny'
    [[ "$output" = *"switch to main"* ]]

    git switch --quiet main
    echo mine > flake.lock
    upgrade $'y\ny'
    [[ "$output" = *"commit or stash"* && "$(cat flake.lock)" = mine ]]

    git commit --quiet -am mine
    upgrade $'y\ny'
    [[ "$output" = *"push your commits"* ]]
    [[ ! -e "$CALLS" ]]
}

@test "with nothing to update it checks, installs and pushes nothing" {
    upgrade $'y\ny'
    : > "$CALLS"
    upgrade $'y\ny'
    [[ $status -eq 0 && "${lines[-1]}" = "Nothing to install." ]]
    ! grep -qE "check|build|darwin-rebuild" "$CALLS"
}

with_inputs() {
    lock='{"nodes":{"root":{"inputs":{"nix-devx":"a","nixpkgs":"b","sops-nix":"c"}}}}'
    echo "$lock" > flake.lock
    git commit --quiet -am inputs
    git push --quiet origin main
}

@test "a new VS Code waits, the rest is updated" {
    with_inputs
    NEWEST='code 2' WITHOUT_VSCODE=rest upgrade $'y\ny'
    [[ $status -eq 0 && "$(system)" = new-system ]]
    grep -qx 'nix flake update nixpkgs sops-nix (logged in)' "$CALLS"
    [[ "$(git -C ../upstream show main:flake.lock main:dev/flake.lock)" = $'rest\nnew' ]]
    [[ "$output" = *"Pushed."*"A new VS Code is out"* ]]

    first=$(git -C ../upstream rev-parse main)
    export WITHOUT_VSCODE='code 2'
    follow_printed_commands
    second=$(git -C ../upstream rev-parse main)
    [[ "$first" != "$second" && "$(git show "$second:flake.lock")" = 'code 2' ]]
    diff - "$CALLS" <<CALLS
devbox vm apply --operator-flake github:screwyprof/nix-config/$first in $HOME
nix flake update nix-devx (logged in)
devbox vm apply --operator-flake github:screwyprof/nix-config/$second in $HOME
devbox down one in $HOME/repo
devbox up one in $HOME/repo
nix-rebuild-host  in $HOME/repo
CALLS
}

@test "the node does not get the old VS Code when the commit for the new one fails" {
    with_inputs
    NEWEST='code 2' WITHOUT_VSCODE=rest upgrade $'y\ny'
    printf '#!/bin/sh\nexit 1\n' > .git/hooks/pre-commit
    chmod +x .git/hooks/pre-commit
    follow_printed_commands || true
    [[ "$(grep -c 'vm apply' "$CALLS")" = 1 ]]
}

@test "a new VS Code is also announced when there is nothing else" {
    with_inputs
    echo new > dev/flake.lock
    git commit --quiet -am dev
    git push --quiet origin main
    NEWEST='code 2' WITHOUT_VSCODE=$lock upgrade ''
    [[ $status -eq 0 && "$output" = *"Nothing to install."*"A new VS Code is out"* ]]
    ! grep -q darwin-rebuild "$CALLS"
}

@test "an update that breaks the configuration is not taken for a new VS Code" {
    with_inputs
    NEWEST=broken upgrade $'y\ny'
    [[ $status -ne 0 && "$(cat flake.lock)" = "$lock" && "$output" != *"VS Code"* ]]
    ! grep -q 'flake update nixpkgs' "$CALLS"
}

@test "without a new VS Code nothing is said about it" {
    upgrade $'y\ny'
    [[ $status -eq 0 && "$output" != *"VS Code"* ]]
}
