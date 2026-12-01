# [env → profile] → rc → login → logout
# :: Configuration for all shells (CurrentUserAllHosts)

# Tests whether this shell will show an interactive prompt (zsh: [[ -o interactive ]])
# The console host only loads PSReadLine when it is going to show a prompt,
# so this is false for `pwsh -Command` and `pwsh -File` but true for `pwsh -NoExit -Command`
# [AI:Claude]
function Test-InteractiveShell() { [bool](Get-Module PSReadLine) }

# Test if a command exists
function Test-Command([string]$Name) {
    [bool](Get-Command -CommandType Application -Name $Name -ErrorAction Ignore)
}

# Configuration for all shells
. ( Join-Path $PSScriptRoot profile.d env.ps1 )

# Configuration for login shells
. ( Join-Path $PSScriptRoot profile.d profile.ps1 )

# env → profile → [rc → login → logout]
if ( Test-InteractiveShell ) {
    # Configuration for interactive shells
    . ( Join-Path $PSScriptRoot profile.d rc.ps1 )

    # Configuration for interactive login shells (all shells in pwsh)
    . ( Join-Path $PSScriptRoot profile.d login.ps1 )

    # The runspace is already Closing when PowerShell.Exiting fires, so pipeline
    # commands (dot-sourcing, Join-Path) fail inside the action. Resolve the path
    # now, read the file with .NET, and run it in a fresh runspace instead.
    # [AI:Claude]
    $logout = Join-Path $PSScriptRoot profile.d logout.ps1
    $null = Register-EngineEvent PowerShell.Exiting -Action {
        # Checked at exit, not at startup, so a logout.ps1 created during the session still runs.
        # File.Exists is .NET, so it works in the closing runspace where Test-Path would not.
        if ( [System.IO.File]::Exists($logout) ) {
            try {
                $ps = [System.Management.Automation.PowerShell]::Create()
                [void]$ps.AddScript([System.IO.File]::ReadAllText($logout))
                $ps.Invoke() | ForEach-Object { [Console]::Error.WriteLine([string]$_) }
                $ps.Dispose()
            } catch {
                [Console]::Error.WriteLine("Logout failed: $_")
            }
        }
    }
}
