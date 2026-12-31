# shpool-pane shell integration for bash (4.4 or newer).
#
# Records whether the shell is sitting at a prompt or running something, so
# that closing a window can tell an empty shell from a busy one and
# shpool-pick can show what each session is doing.
#
# shpool-pane loads this by itself when bash is your login shell. Otherwise
# add this line to ~/.bashrc (it does nothing outside a shpool session):
#
#   source ~/.local/share/shpool-pane/integration.bash
#
# State goes to $XDG_RUNTIME_DIR/shpool-pane/<session>/state as key=value lines.

[ -n "${BASH_VERSION:-}" ] || return 0
[ -n "${SHPOOL_SESSION_NAME:-}" ] && [ -z "${__shpool_pane_dir:-}" ] || return 0
case $- in *i*) ;; *) return 0 ;; esac
# PS0 (run just before a command starts) needs bash 4.4.
((BASH_VERSINFO[0] > 4 || (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] >= 4))) || return 0

__shpool_pane_dir="${XDG_RUNTIME_DIR:-/tmp}/shpool-pane/$SHPOOL_SESSION_NAME"
mkdir -p "$__shpool_pane_dir" 2>/dev/null

# __shpool_pane_mark STATE COMMAND: write the state file and set the terminal
# title (the running command, or just the directory at a prompt). A prompt
# that sets its own title still wins, because it is printed afterwards.
__shpool_pane_mark() {
    local cmd=${2//[$'\n\t']/ } now short=$PWD
    printf -v now '%(%s)T' -1
    cmd=${cmd:0:300}
    printf 'state=%s\nsince=%s\ncwd=%s\ncmd=%s\n' "$1" "$now" "$PWD" "$cmd" \
        2>/dev/null >|"$__shpool_pane_dir/state"
    case ${TERM:-dumb} in dumb | linux) return ;; esac
    [[ $short == "$HOME"* ]] && short="~${short#"$HOME"}"
    if [ -n "$cmd" ]; then
        ((${#cmd} > 60)) && cmd="${cmd:0:60}…"
        printf '\033]2;%s — %s\007' "$cmd" "$short"
    else
        printf '\033]2;%s\007' "$short"
    fi
}

__shpool_pane_idle() {
    local rc=$?
    __shpool_pane_mark idle ''
    return $rc
}

# Runs inside PS0's command substitution, so its output (the title sequence)
# is printed. The command text is the newest history entry; with history off,
# or a command hidden by HISTCONTROL, it can be out of date.
__shpool_pane_busy() {
    local line
    line=$(HISTTIMEFORMAT='' builtin history 1 2>/dev/null)
    [[ $line =~ ^[[:space:]]*[0-9]+\*?[[:space:]]+(.*)$ ]] && line=${BASH_REMATCH[1]}
    __shpool_pane_mark busy "${line:-running}"
}

# Go first in PROMPT_COMMAND and hand on $?, so existing prompt hooks see the
# exit status they expect.
if [[ $(declare -p PROMPT_COMMAND 2>/dev/null) == "declare -a"* ]]; then
    PROMPT_COMMAND=(__shpool_pane_idle "${PROMPT_COMMAND[@]}")
else
    PROMPT_COMMAND="__shpool_pane_idle${PROMPT_COMMAND:+; $PROMPT_COMMAND}"
fi
PS0='$(__shpool_pane_busy)'"${PS0-}"
