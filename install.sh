#!/bin/sh
# Install shpool-pane and shpool-pick for the current user.
#
#   ./install.sh              copy into ~/.local (or $PREFIX)
#   ./install.sh --uninstall  remove them again
#
# Only copies this repository's files. It installs no packages and changes no
# configuration; it tells you what is missing and what to set up.

set -eu

prefix=${PREFIX:-$HOME/.local}
here=$(cd "$(dirname "$0")" && pwd)

if [ "${1:-}" = --uninstall ]; then
    rm -f "$prefix/bin/shpool-pane" "$prefix/bin/shpool-pick"
    for f in integration.ps1 integration.bash integration.zsh; do
        rm -f "$prefix/share/shpool-pane/$f"
    done
    rmdir "$prefix/share/shpool-pane" 2>/dev/null || true
    echo "Removed shpool-pane and shpool-pick from $prefix."
    exit 0
fi

install -Dm755 "$here/bin/shpool-pane" "$prefix/bin/shpool-pane"
install -Dm755 "$here/bin/shpool-pick" "$prefix/bin/shpool-pick"
for f in integration.ps1 integration.bash integration.zsh; do
    install -Dm644 "$here/share/shpool-pane/$f" "$prefix/share/shpool-pane/$f"
done
echo "Installed to $prefix/bin and $prefix/share/shpool-pane."

missing=""
for tool in shpool jq fzf; do
    command -v "$tool" >/dev/null 2>&1 || missing="$missing $tool"
done
[ -z "$missing" ] || echo "Needed but not found:$missing"

optional=""
for tool in tmux curl; do
    command -v "$tool" >/dev/null 2>&1 || optional="$optional $tool"
done
command -v qdbus6 >/dev/null 2>&1 || command -v qdbus-qt6 >/dev/null 2>&1 ||
    command -v qdbus >/dev/null 2>&1 || optional="$optional qdbus"
[ -z "$optional" ] || echo "Optional and not found (see README, Requirements):$optional"

case ":$PATH:" in
    *":$prefix/bin:"*) ;;
    *) echo "Note: $prefix/bin is not on your PATH." ;;
esac

echo "Next: follow 'Set up' in README.md (shpool config, terminal profile)."
