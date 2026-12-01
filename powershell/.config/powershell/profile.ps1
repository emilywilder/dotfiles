# [env → profile] → rc → login → logout
# :: Configuration for all shells (CurrentUserAllHosts)

# Helpers used throughout startup (Test-Command), loaded in every shell
Import-Module Emily.PowerShell.Common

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

    # Configuration for logging out of interactive login shells
    # Run with & (not dot-sourced): it only registers an exit hook, so it needs no global scope
    & ( Join-Path $PSScriptRoot profile.d Register-Logout.ps1 )
}
