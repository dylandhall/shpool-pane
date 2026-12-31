# shpool-pane shell integration for PowerShell.
#
# Loaded by shpool-pane into the pwsh it starts inside a shpool session
# (after your profile). It records whether the shell is sitting at a prompt or
# running something, so that:
#   - closing a window can tell an empty shell from a busy one, and
#   - shpool-pick can show what each session is doing.
#
# State goes to $XDG_RUNTIME_DIR/shpool-pane/<session>/state as key=value lines.

if (-not $env:SHPOOL_SESSION_NAME -or $global:__ShpoolPane) { return }

if (-not (Get-Module PSReadLine)) { Import-Module PSReadLine -ErrorAction Ignore }

$global:__ShpoolPane = @{
    Dir          = [IO.Path]::Combine(($env:XDG_RUNTIME_DIR ?? '/tmp'), 'shpool-pane', $env:SHPOOL_SESSION_NAME)
    OrigPrompt   = ($function:prompt ?? { "PS $PWD> " })
    OrigReadLine = $function:PSConsoleHostReadLine
}
[void][IO.Directory]::CreateDirectory($global:__ShpoolPane.Dir)

function global:__ShpoolPaneMark {
    param([string]$State, [string]$Command)
    try {
        $cwd = $ExecutionContext.SessionState.Path.CurrentFileSystemLocation.ProviderPath
        $cmd = ($Command -replace '\s+', ' ').Trim()
        if ($cmd.Length -gt 300) { $cmd = $cmd.Substring(0, 300) }
        $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        $file = [IO.Path]::Combine($global:__ShpoolPane.Dir, 'state')
        [IO.File]::WriteAllText("$file.tmp", "state=$State`nsince=$now`ncwd=$cwd`ncmd=$cmd`n")
        [IO.File]::Move("$file.tmp", $file, $true)
        # Terminal title: the running command, or just the directory at a
        # prompt. shpool records the title too. A prompt theme that sets its
        # own title still wins, because it is printed afterwards.
        $short = $cwd
        if ($HOME -and $short.StartsWith($HOME)) { $short = '~' + $short.Substring($HOME.Length) }
        if ($State -eq 'busy' -and $cmd) {
            $title = if ($cmd.Length -gt 60) { $cmd.Substring(0, 60) + '…' } else { $cmd }
            $Host.UI.RawUI.WindowTitle = "$title — $short"
        } else {
            $Host.UI.RawUI.WindowTitle = $short
        }
    } catch { }
}

function global:prompt {
    $ok = $global:?
    $code = $global:LASTEXITCODE
    __ShpoolPaneMark idle ''
    # Hand the wrapped prompt the same $? and $LASTEXITCODE it would have seen.
    $orig = $global:__ShpoolPane.OrigPrompt
    $global:LASTEXITCODE = $code
    if (-not $ok) { Write-Error 'shpool-pane' -ErrorAction Ignore }
    & $orig
}

if ($global:__ShpoolPane.OrigReadLine) {
    function global:PSConsoleHostReadLine {
        $ok = $global:?
        $orig = $global:__ShpoolPane.OrigReadLine
        if (-not $ok) { Write-Error 'shpool-pane' -ErrorAction Ignore }
        $line = & $orig
        if ("$line".Trim()) { __ShpoolPaneMark busy "$line" }
        $line
    }
}
