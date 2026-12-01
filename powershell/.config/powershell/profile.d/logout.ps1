# env → profile → rc → login → [logout]
# :: Configuration for logging out of interactive login shells (all shells in pwsh)

# Examples (uncomment to use). This file runs in a fresh runspace at exit, so keep it
# small and fast, and redefine anything you need from the profile.
#
# 1. Log the session end, so you can see how long shells stay open
# $log = Join-Path $env:LOCALAPPDATA 'pwsh-sessions.log'
# "{0:o} exit pid={1}" -f (Get-Date), $PID | Add-Content -Path $log
#
# 2. Stop background jobs this session started, so they don't outlive it
# Get-Job -State Running | Stop-Job -PassThru | Remove-Job
#
# 3. Remove this session's temp files (only the ones your profile names)
# Get-ChildItem $env:TEMP -Filter "pwsh-$PID-*" -ErrorAction SilentlyContinue |
#     Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
#
# 4. Stop a tool the profile started for this shell (only if you know this session started it)
# Get-Process -Name 'some-dev-server' -ErrorAction SilentlyContinue | Stop-Process
