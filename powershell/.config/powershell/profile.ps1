# [env → profile] → rc → login → logout
# :: $PROFILE.CurrentUserAllHosts
# :: Configuration for all shells

# Tests whether this shell will show an interactive prompt (zsh: [[ -o interactive ]])
# The console host only loads PSReadLine when it is going to show a prompt,
# so this is false for `pwsh -Command` and `pwsh -File` but true for `pwsh -NoExit -Command`
# [AI:Claude]
function Test-InteractiveShell() { [bool](Get-Module PSReadLine) }

# Test if a command exists
function Test-Command([string]$Name) {
    Get-Command -CommandType Application -Name $Name -ErrorAction Ignore
}

# Configuration for all shells
. ( Join-Path $PSScriptRoot profile.d env.ps1 )

# Configuration for login shells
. ( Join-Path $PSScriptRoot profile.d profile.ps1 )

# env → profile → [rc → login] → logout
# :: $PROFILE.CurrentUserCurrentHost
if ( Test-InteractiveShell ) {
    # Configuration for interactive shells
    . ( Join-Path $PSScriptRoot profile.d rc.ps1 )

    # Configuration for interactive login shells
    . ( Join-Path $PSScriptRoot profile.d login.ps1 )
}
