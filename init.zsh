# ------------------------------------------------------------------------------
# Zimfw Module: Shims (Smart Command Substitutes)
# ------------------------------------------------------------------------------

_is_human_prompt() {
    [[ -t 1 ]] &&
    [[ -o interactive ]] &&
    [[ "${zsh_eval_context[1]}" == "toplevel" ]] &&
    [[ "${zsh_eval_context[2]}" == "shfunc" ]] &&
    (
        [[ ${#funcstack[@]} -eq 1 ]] ||
        ([[ ${#funcstack[@]} -eq 2 ]] && _list_contains "${funcstack[2]}" ls cat df find)
    )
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

_shim_configured() {
    local command_name=$1
    local style_name=$2
    local env_name=$3
    local env_value="${(P)env_name}"
    local normalized_env_value
    local -a configured_commands=()
    local -a env_commands=()

    zstyle -a ':zsh-shims' "$style_name" configured_commands 2>/dev/null || configured_commands=()

    if [[ -n "$env_value" ]]; then
        normalized_env_value=${env_value//,/ }
        env_commands=(${=normalized_env_value})
        configured_commands+=("${env_commands[@]}")
    fi

    _list_contains "$command_name" "${configured_commands[@]}"
}

_shim_disabled() {
    _shim_configured "$1" disable ZSH_SHIMS_DISABLE
}

_shim_preserves_alias() {
    _shim_configured "$1" preserve-aliases ZSH_SHIMS_PRESERVE_ALIASES
}

_should_install_shim() {
    [[ -o interactive ]] &&
    _has_command "$2" &&
    ! _shim_disabled "$1" &&
    ! (_shim_preserves_alias "$1" && _has_alias "$1")
}

# -----------------------------------------------------------------------------
# SHIMS
# -----------------------------------------------------------------------------

if _should_install_shim ls eza; then
    unalias ls 2>/dev/null

    function ls {
        if _is_human_prompt; then
            command eza --icons --group-directories-first "$@"
        else
            command ls "$@"
        fi
    }
fi

if _should_install_shim cat bat; then
    unalias cat 2>/dev/null

    function cat {
        if _is_human_prompt; then
            command bat --paging=never "$@"
        else
            command cat "$@"
        fi
    }
fi

if _should_install_shim df duf; then
    unalias df 2>/dev/null

    function df {
        if _is_human_prompt; then
            command duf "$@"
        else
            command df "$@"
        fi
    }
fi

if _should_install_shim find bfs; then
    unalias find 2>/dev/null

    function find {
        if _is_human_prompt; then
            command bfs "$@"
        else
            command find "$@"
        fi
    }
fi
