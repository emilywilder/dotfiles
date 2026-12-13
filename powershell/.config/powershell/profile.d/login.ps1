# env → profile → rc → [login] → logout
# :: Configuration for interactive login shells (all shells in pwsh)
# > environment variables for applications that don't need their own module
#   and need to be interactive

# PAGER
# -F or --quit-if-one-screen
# -R or --RAW-CONTROL-CHARS
$env:LESS = '-FR'

# ask-copilot
$env:ASK_COPILOT_OP_REF = "op://Private/ayfhqvevcng77zzehuvgiaa3ey/token"

# Claude Code options
$env:CLAUDE_CODE_USE_POWERSHELL_TOOL = 1

# winfiles profile stubs
# :: on Windows $PROFILE starts as a winfiles stub in Documents\PowerShell, and installers append
#    to it (atuin did); warn so the change gets moved into the dotfiles or dropped
if ($IsWindows) {
    & {
        $stubDir = Join-Path ([Environment]::GetFolderPath('MyDocuments')) PowerShell
        foreach ($name in 'profile.ps1', 'Microsoft.PowerShell_profile.ps1') {
            $stub = Join-Path $stubDir $name
            $problem = Get-ProfileStubProblem $stub
            if ($problem) {
                Write-Warning "$stub $problem; re-apply winfiles (dsc/modules/home/powershell.dsc.yaml) to restore it"
            }
        }
    }
}
