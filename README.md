# shpool-pane

Persistent terminal panes for a GUI terminal, built on [shpool].

You keep using your terminal emulator's own tabs, splits, scrollback and
shortcuts. Every pane quietly runs inside its own shpool session, so a
long-running job survives the window, and you can pick it up later from
another machine over SSH, with a preview to find the right one.

It is two small scripts:

- **`shpool-pane`** is the command your terminal profile runs instead of a
  shell.
- **`shpool-pick`** lists the sessions, previews them and attaches to one.

```
session>
  RUNNING                                   DIRECTORY                     FOR   OPEN       SESSION
  enter attach · ctrl-x kill · ctrl-t label · ctrl-o new · ctrl-r refresh · esc quit
▶ dotnet test                               ~/code/api                    12m   desktop    pane_31_10_30_bkc
▶ [nightly build] make -j16                 ~/code/kernel                 3h    detached   pane_30_14_05_pck
· idle                                      ~/notes                       40s   desktop    pane_31_11_08_tdr
```

Written for and tested with Konsole on KDE Plasma (Wayland), with PowerShell,
bash and zsh. `shpool-pane` should work as the command of any terminal emulator;
the only Konsole-specific part is the preview of sessions that are still open
on the desktop.

<img width="1590" height="1302" alt="image" src="https://github.com/user-attachments/assets/45361dc3-9ff9-4480-9943-2fde4954247c" />

## What it does

- **One session per pane.** Open a tab or split and you get a new shpool
  session, named `pane_<day>_<hour>_<minute>_<random>`.
- **Empty shells close with the window.** Close a window and the session is
  killed if its shell is sitting at a prompt with nothing running. If
  something is running, the session stays.
- **Programs can open windows.** Sessions get the display, Wayland and D-Bus
  variables of the desktop, including sessions created over SSH, so a GUI
  program started from a remote login appears on the host's screen.
- **A picker with previews.** `shpool-pick` shows what each session is
  running, in which directory, for how long, and where it is open, with the
  session's screen beside the list. The list updates by itself.
- **Take-over and return.** Attaching from the picker takes a session over
  from the pane that has it. That pane shows a short notice and takes the
  session back when you detach.

## Requirements

Needed:

- [shpool] with `shpool list --json` that reports `shell_pid` and
  `attachments` (tested with 0.11.8)
- `bash`, [`jq`][jq], and the usual Linux tools (`pgrep`, `setsid`, `stty`)
- [`fzf`][fzf] for the picker (tested with 0.76)

Optional:

- `tmux`, to preview **detached** sessions. Nothing runs inside tmux and you
  never see it; it is borrowed for half a second as an invisible terminal
  (see [Previews](#previews)). Everything else works without it.
- `qdbus6` (or `qdbus-qt6`, `qdbus`), to preview sessions open in **Konsole**
- `curl` and an fzf with Unix-socket `--listen`, for the live-updating list
- bash 4.4+, zsh, or PowerShell 7 with PSReadLine, for shell integration
  (see [Shells](#shells)). Other shells work without it.

## Install

```sh
git clone https://github.com/dylandhall/shpool-pane
cd shpool-pane
./install.sh
```

This copies the two scripts to `~/.local/bin` and the shell integration
scripts to `~/.local/share/shpool-pane`. It installs no packages and edits no
configuration. `./install.sh --uninstall` removes them; `PREFIX=/usr/local`
installs somewhere else.

## Set up

1. **Forward the desktop environment into sessions.** shpool starts shells
   with a near-empty environment. Add the `forward_env` list from
   [`examples/shpool-config.toml`](examples/shpool-config.toml) to
   `~/.config/shpool/config.toml`.

2. **Run the shpool daemon from systemd** (recommended). Otherwise the daemon
   is started by the first pane and lives and dies with that terminal window.

   ```sh
   systemctl --user enable --now shpool.socket
   ```

   Sessions already running under an auto-started daemon end when you switch.

3. **Make it your terminal's command.** For Konsole, copy
   [`examples/Persistent.profile`](examples/Persistent.profile) to
   `~/.local/share/konsole/`, fix the path inside, and make it the default
   profile. For other terminals, set the profile's command to the full path
   of `shpool-pane`.

4. **Choose the shell** (optional). By default sessions run your login shell.
   To use another, copy [`examples/config`](examples/config) to
   `~/.config/shpool-pane/config` and set `SHPOOL_PANE_SHELL`, for example
   `SHPOOL_PANE_SHELL=pwsh`.

## Use

On the desktop, nothing changes: open and close panes as usual.

From anywhere else, connect over SSH and run the picker. The easiest way is an
alias in `~/.ssh/config` on the machine you connect from:

```
Host desk-pool
    HostName your-desktop
    User you
    RequestTTY yes
    RemoteCommand ~/.local/bin/shpool-pick
```

Then `ssh desk-pool` opens the picker. The alias always runs the picker, so
use the plain host name for `scp` or an ordinary shell.

Without an alias:

```sh
ssh -t your-desktop '~/.local/bin/shpool-pick'
```

The full path is needed because a command given to `ssh` does not run in a
login shell, so `~/.local/bin` is usually not on its `PATH`.

| Key | Action |
| --- | --- |
| `enter` | Attach. If the session is open elsewhere, it is taken over. |
| `ctrl-x` | Kill the session. Asks first unless it is idle and detached. |
| `ctrl-t` | Give the session a label, shown in the list. |
| `ctrl-o` | Start a new session. |
| `ctrl-r` | Refresh the list. |
| `esc` | Quit. |

Inside a session, shpool's detach key (`ctrl-space ctrl-q` by default) returns
you to the picker. Typing filters the list.

Attaching or starting a session first empties the terminal, scrollback
included, so what you scroll back through belongs to that session only.

`shpool-pick --list` prints the table once, for scripts.

Sessions are never nested. Run `shpool-pick` from a terminal that is not
itself a session, such as an SSH login. Inside a session it still lists,
previews, labels and kills, but attaching and starting a session are off, and
`shpool-pane` refuses to start.

The `OPEN` column says where a session is attached: `desktop` (a Konsole
pane), `terminal` (a pane of another terminal, or an SSH login), `elsewhere`
(attached by something other than `shpool-pane`), or `detached`.

## When a session is kept

Closing the window keeps the session when any of these is true:

- the shell is running a command;
- the shell has child processes, such as background jobs;
- another terminal has taken the session over.

Detaching with shpool's detach key always keeps the session, idle or not.

A session whose command finishes after its window closed is kept too, so you
can read the result. Kill it from the picker, or open it and close the window.

## Shells

To know whether a shell is idle, `shpool-pane` loads a small integration
script into it. The script records `idle` or `busy`, the command line and the
directory at every prompt and before every command, and sets the terminal
title to the running command. A prompt that sets its own title keeps doing so.
Your rc files and profile are not modified.

| Shell | Integration is loaded |
| --- | --- |
| bash 4.4+, zsh | automatically when it is your login shell; otherwise add one line to your rc file |
| PowerShell 7 | automatically, after your profile |
| others | not available |

The one line, for a bash or zsh that is not your login shell (set with
`SHPOOL_PANE_SHELL`), goes in `~/.bashrc` or `~/.zshrc`. It does nothing
outside a shpool session:

```sh
source ~/.local/share/shpool-pane/integration.bash   # or integration.zsh
```

Without integration, a shell with no child processes counts as idle. That is
wrong for commands the shell runs inside its own process: `read`, `wait`, a
loop of builtins, and most PowerShell commands. For that reason a PowerShell
without integration is never treated as idle. The picker then shows the
foreground process and directory from the process table.

In bash the command text comes from the history, so it can be out of date
when history is off or the command is hidden by `HISTCONTROL`. Idle and busy
are still right.

## Previews

| Session is | Preview | Notes |
| --- | --- | --- |
| open in Konsole | the pane's text, from Konsole over D-Bus | plain text, no colour |
| detached | the screen shpool redraws on attach, in colour | see below |
| open in another terminal | none | shpool allows one client per session |

shpool has no way to look at a session without attaching ([shpool#363]), and
attaching needs a terminal on the other end: shpool resizes the session to
it, the programs inside redraw, and some of them ask the terminal questions
and wait for the answer. So for a detached session the picker starts a
private tmux server with no client and no configuration, sized like the
session, runs `shpool attach` in it, takes the rendered screen with
`tmux capture-pane`, detaches, and stops the server. tmux is used for exactly
that: it is a terminal that can run without a window and hand back what is on
its screen. Your sessions never run inside it.

Full-screen programs redraw once when this happens. A capture is reused for
20 seconds. If shpool gains a way to read a session's screen, tmux goes away.

## How it works

- `shpool-pane` runs `shpool attach` as a child and waits. When the terminal
  hangs up, it starts a detached helper that waits for the daemon to notice,
  checks that nobody else has the session, and kills it if the shell is idle.
- If the attach ends while the session is still alive and attached by another
  client, the pane was taken over: it waits and attaches again when the
  session is free.
- Per-session notes (state, the attached client, label, cached preview) live
  in `$XDG_RUNTIME_DIR/shpool-pane/<session>/` and are removed with the
  session.
- When a session is created without desktop variables, as over SSH, they are
  read from `systemctl --user show-environment`.

## Limits

- Linux only; it reads `/proc`.
- The desktop variables are captured when a session is created. A session
  that outlives a logout keeps the old ones.
- Session names are opaque. The list, labels and previews are how you tell
  sessions apart; shpool cannot rename a session yet ([shpool#57]).
- A window closed in the same instant that a preview captures its session can
  leave an idle session behind. Kill it from the picker.

## Licence

MIT. See [LICENSE](LICENSE).

[shpool]: https://github.com/shell-pool/shpool
[shpool#363]: https://github.com/shell-pool/shpool/issues/363
[shpool#57]: https://github.com/shell-pool/shpool/issues/57
[jq]: https://jqlang.org
[fzf]: https://github.com/junegunn/fzf
