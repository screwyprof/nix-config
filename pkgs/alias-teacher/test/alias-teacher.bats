#!/usr/bin/env bats

# Load test helper to get access to TEST_SHELL variable
source test/test_helper.zsh

@test "basic alias suggestion for git status" {
    run $TEST_SHELL '
        # arrange
        source test/test_helper.zsh
        setup_hardcore_all_mode
        setup_common_git_aliases

        # act
        _check_aliases "git status" "git status"
        _flush_ysu_buffer
    '
    # assert
    echo "$output" | grep -q "Alias found for.*git status"
    echo "$output" | grep -q "GwS.*git status"
}

@test "git diff command shows related aliases" {
    run $TEST_SHELL '
        # arrange
        source test/test_helper.zsh
        setup_hardcore_all_mode
        setup_common_git_aliases

        # act
        _check_aliases "git diff" "git diff"
        _flush_ysu_buffer
    '
    # assert - In ALL mode, should show all git diff related aliases
    echo "$output" | grep -q "Best match for.*git.*diff"
    echo "$output" | grep -q "Gwd"
    echo "$output" | grep -q "Related aliases"
    echo "$output" | grep -q "GwD"
    echo "$output" | grep -q "Gid"
    echo "$output" | grep -q "GiD"
}

@test "git status in ALL mode shows all git status variants" {
    run $TEST_SHELL '
        # arrange
        source test/test_helper.zsh
        setup_hardcore_all_mode
        setup_common_git_aliases

        # act
        _check_aliases "git status" "git status"
        _flush_ysu_buffer
    '

    # assert - ALL mode should show best match + additional recommendations
    echo "$output" | grep -q "Alias found for.*git status" || { echo "❌ Missing exact match for git status"; exit 1; }
    echo "$output" | grep -q "GwS.*git status" || { echo "❌ Missing best match GwS"; exit 1; }
    echo "$output" | grep -q "Related aliases" || { echo "❌ Missing related aliases section"; exit 1; }
    echo "$output" | grep -q "Gws" || { echo "❌ Missing additional recommendation Gws"; exit 1; }
    echo "$output" | grep -q "Gdi" || { echo "❌ Missing additional recommendation Gdi"; exit 1; }
}

@test "git diff --cached shows only cached-related aliases" {
    run $TEST_SHELL '
        # arrange
        source test/test_helper.zsh
        setup_hardcore_all_mode
        setup_common_git_aliases

        # act
        _check_aliases "git diff --cached" "git diff --cached"
        _flush_ysu_buffer
    '

    # assert
    echo "$output" | grep -qv "Gwd" || { echo "❌ Gwd incorrectly included"; exit 1; }
    echo "$output" | grep -qv "GwD" || { echo "❌ GwD incorrectly included"; exit 1; }
    echo "$output" | grep -q "Gid" || { echo "❌ Missing Gid"; exit 1; }
    echo "$output" | grep -q "GiD" || { echo "❌ Missing GiD"; exit 1; }
}

@test "best match should prioritize exact matches over longest partial matches" {
    run $TEST_SHELL '
        # arrange
        source test/test_helper.zsh
        setup_hardcore_all_mode
        setup_common_git_aliases

        # Set up aliases where there is no exact match for "git log"
        # but there is a general "G" alias for "git"

        # act
        _check_aliases "git log" "git log"
        _flush_ysu_buffer
    '
    # assert - The best match should be "G" for "git" since there is no exact "git log" alias
    echo "$output" | grep -q "Best match for.*git log" || { echo "❌ Should show best match for git log"; exit 1; }
    echo "$output" | grep -q "G.*git" || { echo "❌ Should recommend G as best match for git log"; exit 1; }
    echo "$output" | grep -q "GlO" || { echo "❌ Should show GlO as related alias"; exit 1; }
}

@test "git diff should show Best match with G fallback when no exact match exists" {
    run $TEST_SHELL '
        # arrange
        source test/test_helper.zsh
        setup_hardcore_all_mode
        setup_common_git_aliases

        # act
        _check_aliases "git diff" "git diff"
        _flush_ysu_buffer
    '
    # assert - Should show "Best match" not "Exact match" when no exact match exists
    echo "$output" | grep -q "Best match for.*git diff" || { echo "❌ Should show Best match for git diff (no exact match exists)"; exit 1; }
    # Should NOT show "Exact match" when no exact match exists
    echo "$output" | grep -q "Exact match for.*git diff" && { echo "❌ Should NOT show Exact match for git diff (no exact match exists)"; exit 1; }
    # Should NOT show "Alias found for" when no exact match exists
    echo "$output" | grep -q "Alias found for.*git diff" && { echo "❌ Should NOT show Alias found for git diff (no exact match exists)"; exit 1; }
    # G should be the best match since no alias exactly matches "git diff"
    echo "$output" | grep -A1 "Best match for.*git diff" | grep -q "G.*git" || { echo "❌ G should be best match since no exact git diff alias exists"; exit 1; }
    # Should show Related aliases section after best match
    echo "$output" | grep -q "Related aliases" || { echo "❌ Should show Related aliases section"; exit 1; }
}

@test "git status should show Alias found for when exact match exists" {
    run $TEST_SHELL '
        # arrange
        source test/test_helper.zsh
        setup_hardcore_all_mode
        setup_common_git_aliases

        # act
        _check_aliases "git status" "git status"
        _flush_ysu_buffer
    '
    # assert - Should show "Alias found for" when exact match exists (GwS="git status")
    echo "$output" | grep -q "Alias found for.*git status" || { echo "❌ Should show Alias found for git status (exact match exists)"; exit 1; }
    # Should NOT show "Best match" when exact match exists
    echo "$output" | grep -q "Best match for.*git status" && { echo "❌ Should NOT show Best match for git status (exact match exists)"; exit 1; }
    # Should NOT show "Exact match" - use "Alias found for" instead
    echo "$output" | grep -q "Exact match for.*git status" && { echo "❌ Should NOT show Exact match for git status (use Alias found for)"; exit 1; }
    # GwS should be shown as the exact match
    echo "$output" | grep -A1 "Alias found for.*git status" | grep -q "GwS.*git status" || { echo "❌ GwS should be shown as alias for git status"; exit 1; }
}

@test "git diff --cached should show Best match when no exact match exists" {
    run $TEST_SHELL '
        # arrange
        source test/test_helper.zsh
        setup_hardcore_all_mode
        setup_common_git_aliases

        # act
        _check_aliases "git diff --cached" "git diff --cached"
        _flush_ysu_buffer
    '
    # assert - Should show "Best match" not "Exact match" when no exact match exists
    echo "$output" | grep -q "Best match for.*git diff --cached" || { echo "❌ Should show Best match for git diff --cached (no exact match exists)"; exit 1; }
    # Should NOT show "Exact match" when no exact match exists
    echo "$output" | grep -q "Exact match for.*git diff --cached" && { echo "❌ Should NOT show Exact match for git diff --cached (no exact match exists)"; exit 1; }
    # G should be the best match since no alias exactly matches "git diff --cached"
    echo "$output" | grep -A1 "Best match for.*git diff --cached" | grep -q "G.*git" || { echo "❌ G should be best match since no exact git diff --cached alias exists"; exit 1; }
}

@test "the alias with the longest expansion wins when the command has extra arguments" {
    run $TEST_SHELL '
        source test/test_helper.zsh
        setup_hardcore_all_mode
        alias G="git" GwS="git status"
        _check_aliases "git status --short" && _flush_ysu_buffer
    '
    echo "$output" | grep -A1 "Best match for" | grep -q "GwS.*git status"
}

@test "hardcore mode blocks a command that starts with an alias" {
    run $TEST_SHELL '
        source test/test_helper.zsh
        setup_hardcore_all_mode
        alias G="git"
        _handle_command_execution "git log" || echo "blocked"
    '
    [[ "${lines[-1]}" = "blocked" ]]
}

@test "hardcore mode only shows an alias that does more than the command" {
    run $TEST_SHELL '
        source test/test_helper.zsh
        setup_hardcore_all_mode
        alias dra="docker system prune --volumes"
        _handle_command_execution "docker system prune" && _flush_ysu_buffer && echo "runs"
    '
    echo "$output" | grep -q "Similar to.*docker system prune"
    echo "$output" | grep -q "dra.*--volumes"
    [[ "${lines[-1]}" = "runs" ]]
}

@test "hardcore mode lets sudo commands through" {
    run $TEST_SHELL '
        source test/test_helper.zsh
        setup_hardcore_all_mode
        alias cleanup="sudo -H nix-collect-garbage"
        _handle_command_execution "sudo -H nix-collect-garbage" && echo "runs"
    '
    [[ "$output" = "runs" ]]
}

@test "a percent sign in the command is printed as typed" {
    run $TEST_SHELL '
        source test/test_helper.zsh
        setup_hardcore_all_mode
        alias G="git"
        _handle_command_execution "git log --pretty=format:%H%n" || echo "blocked"
    '
    echo "$output" | grep -qF "git log --pretty=format:%H%n"
    echo "$output" | grep -q "Hardcore mode"
}

@test "the shell keeps its own variables" {
    run $TEST_SHELL '
        source test/test_helper.zsh
        setup_hardcore_all_mode
        alias G="git" Gws="git status --short"
        key=k value=v expanded=e formatted_line=f i=n
        _handle_command_execution "git status"
        echo "$key $value $expanded $formatted_line $i"
    '
    [[ "${lines[-1]}" = "k v e f n" ]]
}

# What zsh does with an accepted line: preexec hooks, the command, precmd hooks.
run_accepted() {
    run $TEST_SHELL "
        source test/test_helper.zsh
        setup_hardcore_all_mode
        YSU_MESSAGE_POSITION=$1"'
        alias dra="docker system prune --volumes"
        _handle_command_execution "docker system prune"
        print -u2 "line accepted"
        for hook in $preexec_functions; do $hook; done
        print -u2 "command output"
        for hook in $precmd_functions; do $hook; done
    '
}

@test "position before: a hint is printed before the command runs" {
    run_accepted before
    [[ "$output" = "line accepted"*"dra"*"--volumes"*"command output" ]]
}

@test "position after: a hint is printed after the command" {
    run_accepted after
    [[ "$output" = "line accepted"*"command output"*"dra"*"--volumes"* ]]
}

@test "a message has nothing but its text and colours" {
    run $TEST_SHELL '
        source test/test_helper.zsh
        setup_hardcore_all_mode
        alias GwS="git status"
        _handle_command_execution "git status"
    '
    local esc=$'\e' plain
    plain="$(sed "s/$esc[[(][0-9;]*[A-Za-z]//g" <<< "$output")"
    [[ "$plain" = $'\nAlias found for "git status":\n  GwS → git status\nHardcore mode: Use your alias instead!' ]]
}

@test "the colour codes are what tput prints, and loading prints nothing" {
    for term in xterm-256color xterm screen-256color tmux-256color linux vt100 dumb nosuchterm; do
        run env -i PATH="$PATH" TERM=$term zsh -df -c '
            source alias-teacher.plugin.zsh
            expected=("$(tput sgr0)" "$(tput bold)")
            for i in 1 2 3 4; do expected+=("$(tput setaf $i)"); done 2> /dev/null
            [[ "${(j:|:)expected}" = "$NONE|$BOLD|$RED|$GREEN|$YELLOW|$BLUE" ]]
        ' 2> /dev/null
        [[ $status -eq 0 ]] || { echo "differs on $term"; return 1; }

        run env -i PATH="$PATH" TERM=$term zsh -df -c 'source alias-teacher.plugin.zsh'
        [[ -z "$output" ]] || { echo "loading prints on $term: $output"; return 1; }
    done
}

@test "the prompt does not cover the last line of a blocked command" {
    cat > "$BATS_TEST_TMPDIR/.zshrc" <<'RC'
source test/test_helper.zsh
setup_hardcore_all_mode
alias GwS="git status"
PS1=$'two lines\nready> '
RC
    run timeout 20 $TEST_SHELL '
        zmodload zsh/zpty
        zpty shell "ZDOTDIR='"$BATS_TEST_TMPDIR"' TERM=xterm zsh -di"
        zpty -r shell seen "*ready> "
        zpty -w -n shell "git status"$'\''\r'\''
        zpty -r shell seen "*alias instead!*ready> "
        print -r -- "$seen"
    '
    local cursor_up=$'\e[A'
    [[ "$output" = *"alias instead!"*"ready> "* ]]
    [[ "${output##*alias instead!}" != *"$cursor_up"* ]]
}
