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

# -----------------------------------------------------------------------------
# SHAMS
# -----------------------------------------------------------------------------

if _has_command eza; then
    unalias ls 2>/dev/null

    function ls {
        if _is_human_prompt; then
            command eza --icons --group-directories-first "$@"
        else
            command ls "$@"
        fi
    }
fi

if _has_command bat; then
    unalias cat 2>/dev/null

    function cat {
        if _is_human_prompt; then
            command bat --paging=never "$@"
        else
            command cat "$@"
        fi
    }
fi

if _has_command duf; then
    unalias df 2>/dev/null

    function df {
        if _is_human_prompt; then
            command duf "$@"
        else
            command df "$@"
        fi
    }
fi

if _has_command bfs; then
    unalias find 2>/dev/null

    function find {
        if _is_human_prompt; then
            command bfs "$@"
        else
            command find "$@"
        fi
    }
fi
