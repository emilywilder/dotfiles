# env → profile → [rc] → login → logout
# :: Scope: $PROFILE.CurrentUserCurrentHost
# :: Configuration for interactive shells
# > PSReadLine settings

# •───────•°•❀  PSReadLine  ❀•°•───────•

# Set history file and length
$HistoryFile = Join-Path $env:XDG_STATE_HOME powershell history
$HistoryCount = 12000
# Ensure directory for $HistoryFile exists
New-Item -ItemType Directory -Force -Path (Split-Path $HistoryFile) | Out-Null
# Set history options
Set-PSReadLineOption -HistorySavePath $HistoryFile -MaximumHistoryCount $HistoryCount
# commands to be appended to the history file, and new shells read history (SHARE_HISTORY)
Set-PSReadLineOption -HistorySaveStyle SaveIncrementally
