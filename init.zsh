# ------------------------------------------------------------------------------
# Zimfw Module: Shams (Smart Command Substitutes)
# ------------------------------------------------------------------------------

_is_human_prompt() {
    [[ -t 1 ]] &&
    [[ -o interactive ]] &&
    [[ ${#zsh_eval_context[@]} -eq 2 ]] &&
    [[ "${zsh_eval_context[1]}" == "toplevel" ]] &&
    [[ "${zsh_eval_context[2]}" == "shfunc" ]]
}

_has_command() {
    (( ${+commands[$1]} )) && [[ -x ${commands[$1]} ]]
}

_has_alias() {
    (( ${+aliases[$1]} ))
}

_list_contains() {
    local needle=$1
    shift

    local item
    for item in "$@"; do
        [[ "$item" == "$needle" ]] && return 0
    done

    return 1
}

_sham_configured() {
    local command_name=$1
    local style_name=$2
    local env_name=$3
    local env_value="${(P)env_name}"
    local normalized_env_value
    local -a configured_commands=()
    local -a env_commands=()

    zstyle -a ':zsh-shams' "$style_name" configured_commands 2>/dev/null || configured_commands=()

    if [[ -n "$env_value" ]]; then
        normalized_env_value=${env_value//,/ }
        env_commands=(${=normalized_env_value})
        configured_commands+=("${env_commands[@]}")
    fi

    _list_contains "$command_name" "${configured_commands[@]}"
}

_sham_disabled() {
    _sham_configured "$1" disable ZSH_SHAMS_DISABLE
}

_sham_preserves_alias() {
    _sham_configured "$1" preserve-aliases ZSH_SHAMS_PRESERVE_ALIASES
}

_should_install_sham() {
    [[ -o interactive ]] &&
    _has_command "$2" &&
    ! _sham_disabled "$1" &&
    ! (_sham_preserves_alias "$1" && _has_alias "$1")
}

# -----------------------------------------------------------------------------
# SHAMS
# -----------------------------------------------------------------------------

if _should_install_sham ls eza; then
    unalias ls 2>/dev/null

    function ls {
        if _is_human_prompt; then
            command eza --icons --group-directories-first "$@"
        else
            command ls "$@"
        fi
    }
fi

if _should_install_sham cat bat; then
    unalias cat 2>/dev/null

    function cat {
        if _is_human_prompt; then
            command bat --paging=never "$@"
        else
            command cat "$@"
        fi
    }
fi

if _should_install_sham df duf; then
    unalias df 2>/dev/null

    function df {
        if _is_human_prompt; then
            command duf "$@"
        else
            command df "$@"
        fi
    }
fi

if _should_install_sham find bfs; then
    unalias find 2>/dev/null

    function find {
        if _is_human_prompt; then
            command bfs "$@"
        else
            command find "$@"
        fi
    }
fi
