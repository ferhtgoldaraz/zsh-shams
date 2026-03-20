#!/usr/bin/env zsh

# -- BLINDAJE TTY (Para no romper sudo) --
if [[ -t 0 ]]; then
    SAVED_STTY=$(stty -g 2>/dev/null)
fi

source ./init.zsh

function ls {
    if _is_human_prompt; then
        echo "HUMAN"
    else
        echo "MACHINE"
    fi
}

echo -e "\nRunning SHAMS tests\n"
failures=0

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

run_interactive_case() {
    local snippet=$1

    if (( ! ${+commands[script]} )); then
        echo "SKIP"
        return 0
    fi

    printf 'source ./init.zsh\n%s\nexit\n' "$snippet" |
        script -q -c "zsh -i" /dev/null 2>/dev/null |
        tr -d '\r' |
        grep -E '^(HUMAN|MACHINE)$' |
        tail -n 1
}

run_resolution_case_without_backend() {
    local command_name=$1
    local temp_dir
    local zsh_path=${commands[zsh]}
    local exit_code

    temp_dir=$(command mktemp -d) || return 1
    command ln -s "${commands[$command_name]}" "$temp_dir/$command_name"

    PATH="$temp_dir" "$zsh_path" -fc "source ./init.zsh; whence -w $command_name" 2>/dev/null
    exit_code=$?

    command rm -rf "$temp_dir"
    return $exit_code
}

cleanup() {
    rm -f temp_pipe.txt temp_pipeline.txt temp_eval.txt temp_source.txt dummy_script.zsh temp_subshell.txt /tmp/shams-interactive-test.txt
    
    # -- RESTAURAR TTY --
    if [[ -n "$SAVED_STTY" ]]; then
        stty "$SAVED_STTY" 2>/dev/null
    fi
}

# -- TRAP MEJORADO --
trap cleanup EXIT INT TERM

if (( ${+commands[eza]} )); then
    test_exact_case "ls shim enabled when eza exists" "$(zsh -fc 'source ./init.zsh; whence -w ls')" "ls: function"
fi

if (( ${+commands[bat]} )); then
    test_exact_case "cat shim enabled when bat exists" "$(zsh -fc 'source ./init.zsh; whence -w cat')" "cat: function"
fi

if (( ${+commands[duf]} )); then
    test_exact_case "df shim enabled when duf exists" "$(zsh -fc 'source ./init.zsh; whence -w df')" "df: function"
fi

if (( ${+commands[bfs]} )); then
    test_exact_case "find shim enabled when bfs exists" "$(zsh -fc 'source ./init.zsh; whence -w find')" "find: function"
fi

# Corregido: Ya no pasamos el segundo argumento fantasma
test_exact_case "ls shim disabled when backend is missing" "$(run_resolution_case_without_backend ls)" "ls: command"
test_exact_case "cat shim disabled when backend is missing" "$(run_resolution_case_without_backend cat)" "cat: command"
test_exact_case "df shim disabled when backend is missing" "$(run_resolution_case_without_backend df)" "df: command"
test_exact_case "find shim disabled when backend is missing" "$(run_resolution_case_without_backend find)" "find: command"

test_case "Script execution" "$(ls)"

ls > temp_pipe.txt
test_case "Redirection to file (> file)" "$(cat temp_pipe.txt)"

(ls > temp_subshell.txt)
test_case "Subshell '(ls)'" "$(cat temp_subshell.txt)"

test_case "Command substitution '\$(ls)'" "$(echo $(ls))"

ls | command cat > temp_pipeline.txt
test_case "Pipeline 'ls | cat'" "$(cat temp_pipeline.txt)"

eval "ls > temp_eval.txt"
test_case "Execution via 'eval'" "$(cat temp_eval.txt)"

echo "ls > temp_source.txt" > dummy_script.zsh
source dummy_script.zsh
test_case "Execution inside 'source'" "$(cat temp_source.txt)"

wrapper() {
    ls
}

test_case "Nested shell function" "$(wrapper)"

interactive_direct_result=$(run_interactive_case 'if _is_human_prompt; then print HUMAN; else print MACHINE; fi')
if [[ "$interactive_direct_result" == "SKIP" ]]; then
    echo "SKIP: Interactive prompt proof cases require the 'script' command"
else
    test_human_case "Interactive prompt direct call" "$interactive_direct_result"

    interactive_redirect_result=$(run_interactive_case 'if _is_human_prompt; then print HUMAN; else print MACHINE; fi > /tmp/shams-interactive-test.txt; command cat /tmp/shams-interactive-test.txt; rm -f /tmp/shams-interactive-test.txt')
    test_case "Interactive prompt with redirection" "$interactive_redirect_result"

    interactive_nested_result=$(run_interactive_case 'function wrapper { if _is_human_prompt; then print HUMAN; else print MACHINE; fi }; wrapper')
    test_case "Interactive prompt through wrapper" "$interactive_nested_result"
fi

echo -e "\nTest result summary:"
if [[ $failures -eq 0 ]]; then
    echo -e "SUCCESS: 0 incorrect classifications."
else
    echo -e "FAILURE: $failures cases broke the guard."
fi