# shpool-pane shell integration for zsh.
#
# Records whether the shell is sitting at a prompt or running something, so
# that closing a window can tell an empty shell from a busy one and
# shpool-pick can show what each session is doing.
#
# shpool-pane loads this by itself when zsh is your login shell. Otherwise
# add this line to ~/.zshrc (it does nothing outside a shpool session):
#
#   source ~/.local/share/shpool-pane/integration.zsh
#
# State goes to $XDG_RUNTIME_DIR/shpool-pane/<session>/state as key=value lines.

[ -n "${ZSH_VERSION:-}" ] || return 0
[[ -n ${SHPOOL_SESSION_NAME:-} && -z ${__shpool_pane_dir:-} && -o interactive ]] || return 0

zmodload zsh/datetime 2>/dev/null
__shpool_pane_dir="${XDG_RUNTIME_DIR:-/tmp}/shpool-pane/$SHPOOL_SESSION_NAME"
mkdir -p $__shpool_pane_dir 2>/dev/null

# __shpool_pane_mark STATE COMMAND: write the state file and set the terminal
# title (the running command, or just the directory at a prompt). A prompt
# that sets its own title still wins, because it is printed afterwards.
__shpool_pane_mark() {
    emulate -L zsh
    local cmd=${2//[$'\n\t']/ } short=$PWD
    cmd=${cmd[1,300]}
    printf 'state=%s\nsince=%s\ncwd=%s\ncmd=%s\n' $1 ${EPOCHSECONDS:-$(date +%s)} $PWD "$cmd" \
        2>/dev/null >|$__shpool_pane_dir/state
    case ${TERM:-dumb} in dumb | linux) return ;; esac
    [[ $short == $HOME* ]] && short="~${short#$HOME}"
    if [[ -n $cmd ]]; then
        ((${#cmd} > 60)) && cmd="${cmd[1,60]}…"
        printf '\033]2;%s — %s\007' "$cmd" "$short"
    else
        printf '\033]2;%s\007' "$short"
    fi
}

__shpool_pane_precmd() {
    local rc=$?
    __shpool_pane_mark idle ''
    return $rc
}

__shpool_pane_preexec() {
    __shpool_pane_mark busy "${1:-running}"
}

# Go first among the prompt hooks, so a theme that sets the title still wins.
typeset -ga precmd_functions preexec_functions
precmd_functions=(__shpool_pane_precmd $precmd_functions)
preexec_functions+=(__shpool_pane_preexec)
