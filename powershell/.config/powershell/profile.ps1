# [env → profile] → rc → login → logout
# :: $PROFILE.CurrentUserAllHosts
# :: Configuration for all shells

# Tests whether this shell will show an interactive prompt (zsh: [[ -o interactive ]])
# The console host only loads PSReadLine when it is going to show a prompt,
# so this is false for `pwsh -Command` and `pwsh -File` but true for `pwsh -NoExit -Command`
# [AI:Claude]
function Test-InteractiveShell() { [bool](Get-Module PSReadLine) }

$d = Join-Path $PSScriptRoot profile.d

# Configuration for all shells
. $d/env.ps1

# Configuration for login shells
. $d/profile.ps1

# env → profile → [rc → login] → logout
# :: $PROFILE.CurrentUserCurrentHost
if ( Test-InteractiveShell ) {
    # Configuration for interactive shells
    . $d/rc.ps1

    # Configuration for interactive login shells
    . $d/login.ps1
}
