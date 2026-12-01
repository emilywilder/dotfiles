# env → profile → [rc] → login → logout
# :: Configuration for interactive shells
# > pwsh settings

# History
# :: Set history file and length
$HistoryFile = Join-Path $env:XDG_STATE_HOME powershell history
# :: History entries (HISTSIZE)
$HistoryCount = 12000
# :: Ensure directory for $HistoryFile exists
New-Item -ItemType Directory -Force -Path (Split-Path $HistoryFile) | Out-Null
# :: Set history options
Set-PSReadLineOption -HistorySavePath $HistoryFile -MaximumHistoryCount $HistoryCount
# :: Put cursor at end of line for history selection
Set-PSReadLineOption -HistorySearchCursorMovesToEnd

Remove-Variable HistoryFile, HistoryCount

# Options
# :: don't cycle through options (NO_AUTO_MENU)
# :: this will be overridden by fzf later but this is the base functionality i want when
# :: fzf isn't available (or PSFzf doesn't load)
Set-PSReadLineKeyHandler -Key Tab -Function Complete
# :: pwsh already has a dynamic prompt (PROMPT_SUBST)
# :: commands to be appended to the history file, and new shells read history (SHARE_HISTORY)
Set-PSReadLineOption -HistorySaveStyle SaveIncrementally

# Completion
# :: pwsh already has completion enabled (compinit)

# Sources
. (Join-Path $PSScriptRoot rc.d home-manager.ps1)
# :: prompt (using omp for now)
. (Join-Path $PSScriptRoot rc.d omp.ps1)
. (Join-Path $PSScriptRoot rc.d keybindings.ps1)
# :: functions (using Emily.PowerShell.Functions)
. (Join-Path $PSScriptRoot rc.d colors.ps1)
. (Join-Path $PSScriptRoot rc.d direnv.ps1)
. (Join-Path $PSScriptRoot rc.d atuin.ps1)
# :: plugins
. (Join-Path $PSScriptRoot rc.d wsl.ps1)
. (Join-Path $PSScriptRoot rc.d just.ps1)
. (Join-Path $PSScriptRoot rc.d glow.ps1)
. (Join-Path $PSScriptRoot rc.d fzf.ps1)
. (Join-Path $PSScriptRoot rc.d mise.ps1)

# Modules
Import-Module Emily.PowerShell.Aliases
Import-Module Emily.PowerShell.Functions
Import-Module Emily.PowerShell.GitHub
Import-Module Emily.PowerShell.Claude -DisableNameChecking
# :: Module cleanup
(Get-Module Emily.PowerShell.Aliases).OnRemove = {
    if ($IsWindows) {
        Set-Alias ls Get-ChildItem -Scope Global -Option AllScope
        Set-Alias diff Compare-Object -Scope Global -Option AllScope
    }
}
