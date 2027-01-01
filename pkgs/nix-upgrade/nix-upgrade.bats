#!/usr/bin/env bats
# git is real. `nix` and `darwin-rebuild` are stand-ins that note how they were called.

setup() {
    cd "$BATS_TEST_TMPDIR"
    export HOME=$PWD CALLS=$PWD/calls NIX_UPGRADE_PROFILE=$PWD/profile NEW=$PWD/new-system
    export GIT_CONFIG_NOSYSTEM=1 PATH=$PWD/bin:$PATH
    git config --global user.name test
    git config --global user.email test@localhost
    git config --global init.defaultBranch main

    mkdir bin old-system new-system
    ln -s "$PWD/old-system" profile
    cat > bin/nix <<'SH'
#!/bin/sh
echo "nix $*" >> "$CALLS"
case "$*" in
    "$FAIL"*) exit 1 ;;
    "flake update") echo new > flake.lock ;;
    "flake update --flake ./dev") echo new > dev/flake.lock ;;
    build*) echo "$NEW" ;;
esac
SH
    cat > bin/darwin-rebuild <<'SH'
#!/bin/sh
echo "darwin-rebuild $*" >> "$CALLS"
case "$1" in
    switch) ln -sfn "$NEW" "$NIX_UPGRADE_PROFILE"; [ "$FAIL" != switch ] ;;
    --rollback) ln -sfn "$HOME/old-system" "$NIX_UPGRADE_PROFILE" ;;
esac
SH
    chmod +x bin/*
    export FAIL=nothing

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

assert_undone() {
    [[ $status -ne 0 ]]
    [[ "$(cat flake.lock dev/flake.lock)" = $'old\nold' ]]
    [[ -z "$(git status --porcelain)" ]]
    [[ "$(git -C ../upstream log --format=%s main)" = first ]]
    [[ "$(readlink ../profile)" = "$HOME/old-system" ]]
}

@test "two times yes installs the new system and pushes both locks" {
    upgrade $'y\ny'
    [[ $status -eq 0 ]]
    [[ "$(readlink ../profile)" = "$NEW" ]]
    [[ "$(git -C ../upstream show main:flake.lock main:dev/flake.lock)" = $'new\nnew' ]]
    [[ "${lines[-1]}" = *"nix-config/$(git -C ../upstream rev-parse main)" ]]
}

@test "no to installing undoes the locks and installs nothing" {
    upgrade n
    assert_undone
    ! grep -q darwin-rebuild "$CALLS"
}

@test "no to 'does it work' goes back to the old system" {
    upgrade $'y\nn'
    assert_undone
    grep -qx 'darwin-rebuild --rollback --sudo' "$CALLS"
}

@test "a failure at any step undoes everything" {
    for FAIL in "flake update --flake" "flake check" eval build switch; do
        : > "$CALLS"
        upgrade $'y\ny'
        assert_undone || { echo "not undone after: $FAIL"; return 1; }
    done
}

@test "a system that stays the same is not installed, the locks are still pushed" {
    NEW=$HOME/old-system upgrade y
    [[ $status -eq 0 ]]
    ! grep -q darwin-rebuild "$CALLS"
    [[ "$(git -C ../upstream show main:flake.lock)" = new ]]
}

@test "a failed push keeps the system and the commit" {
    git remote set-url --push origin "$HOME/nowhere"
    upgrade $'y\ny'
    [[ $status -ne 0 ]]
    [[ "$(readlink ../profile)" = "$NEW" ]]
    [[ "$(git show HEAD:flake.lock)" = new ]]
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
    [[ $status -eq 0 && "${lines[-1]}" = "Everything is up to date." ]]
    [[ "$(cat "$CALLS")" = $'nix flake update\nnix flake update --flake ./dev' ]]
}
