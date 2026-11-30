# env → profile → [rc] → login → logout
# :: Scope: $PROFILE.CurrentUserCurrentHost
# :: Configuration for interactive shells
# > pwsh settings

# History
# :: Set history file and length
$HistoryFile = Join-Path $env:XDG_STATE_HOME powershell history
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
Set-PSReadLineKeyHandler -Key Tab -Function Complete
# :: pwsh already has a dynamic prompt (PROMPT_SUBST)
# :: commands to be appended to the history file, and new shells read history (SHARE_HISTORY)
Set-PSReadLineOption -HistorySaveStyle SaveIncrementally

# Completion
# :: pwsh already has completion enabled (compinit)

# Sources
# :: home-manager
# :: prompt (using omp for now)
. (Join-Path $PSScriptRoot rc.d omp.ps1)
# :: keybindings
. (Join-Path $PSScriptRoot rc.d keybindings.ps1)
# :: aliases
. (Join-Path $PSScriptRoot rc.d aliases.ps1)
# :: functions
# :: colors
. (Join-Path $PSScriptRoot rc.d colors.ps1)
# :: direnv
. (Join-Path $PSScriptRoot rc.d direnv.ps1)
# :: atuin
. (Join-Path $PSScriptRoot rc.d atuin.ps1)
# :: plugins
# :: wsl
# :: just
. (Join-Path $PSScriptRoot rc.d just.ps1)
# :: glow
. (Join-Path $PSScriptRoot rc.d glow.ps1)
# :: fzf
. (Join-Path $PSScriptRoot rc.d fzf.ps1)
# :: mise
. (Join-Path $PSScriptRoot rc.d mise.ps1)

# Modules
# :: My custom command aliases and functions
Import-Module Emily.Commands
