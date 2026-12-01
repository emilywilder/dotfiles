# env → profile → rc → login → [logout]
# :: Runs logout.ps1 when the shell exits

# The runspace is already Closing when PowerShell.Exiting fires, so pipeline
# commands (dot-sourcing, Join-Path) fail inside the action. Resolve the path
# now, read the file with .NET, and run it in a fresh runspace instead.
# [AI:Claude]
$job = Register-EngineEvent PowerShell.Exiting -Action {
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

# The action runs in its own module, so profile variables don't reach it
# (-MessageData and .GetNewClosure() don't work either). Set $logout there.
$job.Module.SessionState.PSVariable.Set('logout', (Join-Path $PSScriptRoot logout.ps1))
