#!/usr/bin/env zsh

TEST_DIR=${0:A:h}
INIT_FILE="$TEST_DIR/init.zsh"
INIT_FILE_QUOTED=${(q)INIT_FILE}
TEST_WORK_ROOT="$TEST_DIR/.test-work"
command mkdir -p "$TEST_WORK_ROOT" || exit 1
TEST_TMPDIR=$(command mktemp -d "$TEST_WORK_ROOT/zsh-shims.XXXXXX") || exit 1
TEST_TMPDIR_QUOTED=${(q)TEST_TMPDIR}
ZSH_BIN=${commands[zsh]}
SCRIPT_BIN=${commands[script]-}
TEMP_DIRS=("$TEST_TMPDIR")

# Preserve the current TTY state so interactive probes do not leave it altered.
if [[ -t 0 ]]; then
    SAVED_STTY=$(stty -g 2>/dev/null)
fi

echo -e "\nRunning SHIMS tests\n"
failures=0
skips=0

test_skip_case() {
    local name=$1
    ((skips++))
    echo -e "SKIP: $name"
}

test_exact_case() {
    local name=$1
    local result=$2
    local expected=$3

    if [[ "$result" == "$expected" ]]; then
        echo -e "PASS: $name -> $result"
    else
        echo -e "FAIL: $name -> expected '$expected' but got '$result'"
        ((failures++))
    fi
}

test_case() {
    local name=$1
    local result=$2
    if [[ "$result" == "MACHINE" ]]; then
        echo -e "PASS: $name -> blocked correctly (MACHINE)"
    else
        echo -e "FAIL: $name -> false positive (returned: $result)"
        ((failures++))
    fi
}

test_human_case() {
    local name=$1
    local result=$2
    if [[ "$result" == "HUMAN" ]]; then
        echo -e "PASS: $name -> allowed correctly (HUMAN)"
    else
        echo -e "FAIL: $name -> false negative (returned: $result)"
        ((failures++))
    fi
}

test_optional_exact_case() {
    local name=$1
    local result=$2
    local expected=$3

    if [[ "$result" == "SKIP" || -z "$result" ]]; then
        test_skip_case "$name"
    else
        test_exact_case "$name" "$result" "$expected"
    fi
}

test_command_resolution_case() {
    local name=$1
    local result=$2
    local expected=$3

    test_optional_exact_case "$name" "$result" "$expected"
}

test_shim_installation_case() {
    local command_name=$1
    local backend_name=$2

    if (( ${+commands[$backend_name]} )); then
        test_optional_exact_case "$command_name shim enabled when $backend_name exists" \
            "$(run_interactive_resolution_case "$command_name" "source $INIT_FILE_QUOTED; whence -w $command_name")" \
            "$command_name: function"
    fi

    test_exact_case "$command_name shim not installed in non-interactive shell" \
        "$(run_noninteractive_command "source $INIT_FILE_QUOTED; whence -w $command_name")" \
        "$command_name: command"

    test_exact_case "$command_name shim disabled when backend is missing" \
        "$(run_resolution_case_without_backend "$command_name")" \
        "$command_name: command"
}

test_alias_policy_cases() {
    local command_name=$1
    local backend_name=$2
    local alias_value=$3
    local command_only_path=$4

    if (( ${+commands[$backend_name]} )); then
        test_optional_exact_case "$command_name alias is removed when shim installs" \
            "$(run_interactive_match "alias $command_name='$alias_value'; source $INIT_FILE_QUOTED; alias $command_name >/dev/null 2>&1 && print ALIAS_PRESENT || print ALIAS_REMOVED" '^(ALIAS_PRESENT|ALIAS_REMOVED)$')" \
            "ALIAS_REMOVED"

        test_optional_exact_case "$command_name alias is overridden when shim installs" \
            "$(run_interactive_resolution_case "$command_name" "alias $command_name='$alias_value'; source $INIT_FILE_QUOTED; whence -w $command_name")" \
            "$command_name: function"

        test_command_resolution_case "$command_name alias survives when shim is disabled via env" \
            "$(run_interactive_resolution_case "$command_name" "export ZSH_SHIMS_DISABLE='$command_name'; alias $command_name='$alias_value'; source $INIT_FILE_QUOTED; whence -w $command_name")" \
            "$command_name: alias"

        test_command_resolution_case "$command_name alias survives when shim is disabled via zstyle" \
            "$(run_interactive_resolution_case "$command_name" "zstyle ':zsh-shims' disable $command_name; alias $command_name='$alias_value'; source $INIT_FILE_QUOTED; whence -w $command_name")" \
            "$command_name: alias"

        test_command_resolution_case "$command_name alias survives when preserve-aliases env is set" \
            "$(run_interactive_resolution_case "$command_name" "export ZSH_SHIMS_PRESERVE_ALIASES='$command_name'; alias $command_name='$alias_value'; source $INIT_FILE_QUOTED; whence -w $command_name")" \
            "$command_name: alias"

        test_command_resolution_case "$command_name alias survives when preserve-aliases zstyle is set" \
            "$(run_interactive_resolution_case "$command_name" "zstyle ':zsh-shims' preserve-aliases $command_name; alias $command_name='$alias_value'; source $INIT_FILE_QUOTED; whence -w $command_name")" \
            "$command_name: alias"

        test_command_resolution_case "$command_name shim still installs when preserve-aliases env is set without an alias" \
            "$(run_interactive_resolution_case "$command_name" "export ZSH_SHIMS_PRESERVE_ALIASES='$command_name'; source $INIT_FILE_QUOTED; whence -w $command_name")" \
            "$command_name: function"

        test_command_resolution_case "$command_name shim still installs when preserve-aliases zstyle is set without an alias" \
            "$(run_interactive_resolution_case "$command_name" "zstyle ':zsh-shims' preserve-aliases $command_name; source $INIT_FILE_QUOTED; whence -w $command_name")" \
            "$command_name: function"

    fi

    test_optional_exact_case "$command_name alias survives when backend is missing" \
        "$(run_interactive_resolution_case "$command_name" "alias $command_name='$alias_value'; source $INIT_FILE_QUOTED; whence -w $command_name" "$command_only_path")" \
        "$command_name: alias"
}

run_noninteractive_command() {
    local command_text=$1
    local path_override=$2

    if [[ -n "$path_override" ]]; then
        PATH="$path_override" "$ZSH_BIN" -dfc "$command_text"
    else
        "$ZSH_BIN" -dfc "$command_text"
    fi
}

run_noninteractive_match() {
    local command_text=$1
    local pattern=$2
    local path_override=$3

    run_noninteractive_command "$command_text" "$path_override" |
        grep -E "$pattern" |
        tail -n 1
}

run_noninteractive_human_machine_case() {
    local command_text=$1
    local path_override=$2
    local probe_command="source $INIT_FILE_QUOTED; function ls { if _is_human_prompt; then print HUMAN; else print MACHINE; fi }; $command_text"

    run_noninteractive_match "$probe_command" '^(HUMAN|MACHINE)$' "$path_override"
}

run_interactive_output() {
    local command_text=$1
    local path_override=$2
    local effective_path=$PATH
    local shell_command="env ZDOTDIR=${TEST_TMPDIR_QUOTED} HOME=${TEST_TMPDIR_QUOTED}"

    if [[ -z "$SCRIPT_BIN" ]]; then
        echo "SKIP"
        return 0
    fi

    if [[ -n "$path_override" ]]; then
        effective_path=$path_override
    fi

    shell_command+=" PATH=${(q)effective_path}"

    shell_command+=" ${(q)ZSH_BIN} -dfi"

    printf '%s\nexit\n' "$command_text" |
        "$SCRIPT_BIN" -q -c "$shell_command" /dev/null 2>/dev/null |
        tr -d '\r' |
        sed '/^$/d'
}

run_interactive_match() {
    local command_text=$1
    local pattern=$2
    local path_override=$3

    if [[ -z "$SCRIPT_BIN" ]]; then
        echo "SKIP"
        return 0
    fi

    run_interactive_output "$command_text" "$path_override" |
        grep -E "$pattern" |
        tail -n 1
}

make_command_only_path() {
    local command_name=$1
    local temp_dir

    temp_dir=$(command mktemp -d "$TEST_WORK_ROOT/zsh-shims-path.XXXXXX") || return 1
    TEMP_DIRS+=("$temp_dir")
    command ln -s "${commands[$command_name]}" "$temp_dir/$command_name"
    print -r -- "$temp_dir"
}

run_resolution_case_without_backend() {
    local command_name=$1
    local zsh_path=${commands[zsh]}
    local exit_code
    local temp_dir

    temp_dir=$(make_command_only_path "$command_name") || return 1

    PATH="$temp_dir" "$zsh_path" -dfc "source $INIT_FILE_QUOTED; whence -w $command_name" 2>/dev/null
    exit_code=$?

    return $exit_code
}

run_interactive_human_machine_case() {
    local command_text=$1

    run_interactive_match "$command_text" '^(HUMAN|MACHINE)$'
}

run_interactive_resolution_case() {
    local command_name=$1
    local command_text=$2
    local path_override=$3

    run_interactive_match "$command_text" "^${command_name}: (function|alias|command)$" "$path_override"
}

cleanup() {
    command rm -rf -- "${TEMP_DIRS[@]}"
    
    # Restore the original TTY state after the test run.
    if [[ -n "$SAVED_STTY" ]]; then
        stty "$SAVED_STTY" 2>/dev/null
    fi
}

# Clean up on normal exit and common interruptions.
trap cleanup EXIT INT TERM

test_shim_installation_case ls eza
test_shim_installation_case cat bat
test_shim_installation_case df duf
test_shim_installation_case find bfs

ls_only_path=$(make_command_only_path ls)
cat_only_path=$(make_command_only_path cat)
df_only_path=$(make_command_only_path df)
find_only_path=$(make_command_only_path find)

test_alias_policy_cases ls eza "ls --color=auto" "$ls_only_path"
test_alias_policy_cases cat bat "cat -n" "$cat_only_path"
test_alias_policy_cases df duf "df -h" "$df_only_path"
test_alias_policy_cases find bfs "find . -maxdepth 1" "$find_only_path"

if [[ "${ZSH_SHIMS_TEST_MARKERS:-0}" == "1" ]]; then
    test_optional_exact_case "ls interactive shim dispatches to eza" \
        "$(run_interactive_match "source $INIT_FILE_QUOTED; ls" '^BACKEND_EZA$')" \
        "BACKEND_EZA"
    test_optional_exact_case "cat interactive shim dispatches to bat" \
        "$(run_interactive_match "source $INIT_FILE_QUOTED; cat $INIT_FILE_QUOTED" '^BACKEND_BAT$')" \
        "BACKEND_BAT"
    test_optional_exact_case "df interactive shim dispatches to duf" \
        "$(run_interactive_match "source $INIT_FILE_QUOTED; df" '^BACKEND_DUF$')" \
        "BACKEND_DUF"
    test_optional_exact_case "find interactive shim dispatches to bfs" \
        "$(run_interactive_match "source $INIT_FILE_QUOTED; find . -maxdepth 0" '^BACKEND_BFS$')" \
        "BACKEND_BFS"
fi

PIPE_FILE="$TEST_TMPDIR/temp_pipe.txt"
PIPE_FILE_QUOTED=${(q)PIPE_FILE}
PIPELINE_FILE="$TEST_TMPDIR/temp_pipeline.txt"
PIPELINE_FILE_QUOTED=${(q)PIPELINE_FILE}
EVAL_FILE="$TEST_TMPDIR/temp_eval.txt"
EVAL_FILE_QUOTED=${(q)EVAL_FILE}
SOURCE_FILE="$TEST_TMPDIR/temp_source.txt"
SOURCE_FILE_QUOTED=${(q)SOURCE_FILE}
SUBSHELL_FILE="$TEST_TMPDIR/temp_subshell.txt"
SUBSHELL_FILE_QUOTED=${(q)SUBSHELL_FILE}
DUMMY_SCRIPT="$TEST_TMPDIR/dummy_script.zsh"
DUMMY_SCRIPT_QUOTED=${(q)DUMMY_SCRIPT}
INTERACTIVE_REDIRECT_FILE="$TEST_TMPDIR/interactive-test.txt"
INTERACTIVE_REDIRECT_FILE_QUOTED=${(q)INTERACTIVE_REDIRECT_FILE}

test_case "Script execution" "$(run_noninteractive_human_machine_case "ls")"

test_case "Redirection to file (> file)" \
    "$(run_noninteractive_human_machine_case "ls > $PIPE_FILE_QUOTED; command cat $PIPE_FILE_QUOTED")"

test_case "Subshell '(ls)'" \
    "$(run_noninteractive_human_machine_case "(ls > $SUBSHELL_FILE_QUOTED); command cat $SUBSHELL_FILE_QUOTED")"

test_case "Command substitution '\$(ls)'" \
    "$(run_noninteractive_human_machine_case 'print -- $(ls)')"

test_case "Pipeline 'ls | cat'" \
    "$(run_noninteractive_human_machine_case "ls | command cat > $PIPELINE_FILE_QUOTED; command cat $PIPELINE_FILE_QUOTED")"

test_case "Execution via 'eval'" \
    "$(run_noninteractive_human_machine_case "eval 'ls > $EVAL_FILE_QUOTED'; command cat $EVAL_FILE_QUOTED")"

print -r -- "ls > $SOURCE_FILE_QUOTED" > "$DUMMY_SCRIPT"
test_case "Execution inside 'source'" \
    "$(run_noninteractive_human_machine_case "source $DUMMY_SCRIPT_QUOTED; command cat $SOURCE_FILE_QUOTED")"

test_case "Nested shell function" \
    "$(run_noninteractive_human_machine_case 'function wrapper { ls; }; wrapper')"

interactive_direct_result=$(run_interactive_human_machine_case "source $INIT_FILE_QUOTED; if _is_human_prompt; then print HUMAN; else print MACHINE; fi")
if [[ "$interactive_direct_result" == "SKIP" ]]; then
    echo "SKIP: Interactive prompt proof cases require the 'script' command"
else
    test_human_case "Interactive prompt direct call" "$interactive_direct_result"

    interactive_redirect_result=$(run_interactive_human_machine_case "source $INIT_FILE_QUOTED; if _is_human_prompt; then print HUMAN; else print MACHINE; fi > $INTERACTIVE_REDIRECT_FILE_QUOTED; command cat $INTERACTIVE_REDIRECT_FILE_QUOTED")
    test_case "Interactive prompt with redirection" "$interactive_redirect_result"

    interactive_nested_result=$(run_interactive_human_machine_case "source $INIT_FILE_QUOTED; function wrapper { if _is_human_prompt; then print HUMAN; else print MACHINE; fi }; wrapper")
    test_case "Interactive prompt through wrapper" "$interactive_nested_result"
fi

echo -e "\nTest result summary:"
if [[ $skips -ne 0 && "${ZSH_SHIMS_FAIL_ON_SKIP:-0}" == "1" ]]; then
    echo -e "FAILURE: $skips tests were skipped."
    exit 1
fi

if [[ $failures -eq 0 ]]; then
    echo -e "SUCCESS: 0 incorrect classifications."
else
    echo -e "FAILURE: $failures cases broke the guard."
fi