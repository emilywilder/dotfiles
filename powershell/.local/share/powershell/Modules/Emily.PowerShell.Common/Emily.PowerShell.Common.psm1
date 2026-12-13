# Emily.PowerShell.Common Module

# profile.ps1 imports this in every shell, so keep it cheap to load:
# only function definitions (no top-level code), no RequiredModules,
# and list each function by name in FunctionsToExport
# Revisit if this needs to do anything outside of these considerations.

# Tests whether this shell will show an interactive prompt (zsh: [[ -o interactive ]])
# The console host only loads PSReadLine when it is going to show a prompt,
# so this is false for `pwsh -Command` and `pwsh -File` but true for `pwsh -NoExit -Command`
# [AI:Claude]
function Test-InteractiveShell() {
    [bool](Get-Module PSReadLine)
}

# Test if a command exists
function Test-Command([string]$Name) {
    [bool](Get-Command -CommandType Application -Name $Name -ErrorAction Ignore)
}

# security check op before trusting it
function Get-TrustedOp {
    if (-not $script:op) {
        $cmd = Get-Command op -CommandType Application -ErrorAction Ignore | Select-Object -First 1
        if (-not $cmd) {
            throw '1Password CLI (op) not found'
        }
        if ($IsWindows) {
            $sig = Get-AuthenticodeSignature $cmd.Source
            if (
            $sig.Status -ne 'Valid' -or
                    $sig.SignerCertificate.GetNameInfo('SimpleName', $false) -ne 'AgileBits'
            ) {
                throw "untrusted op: $( $cmd.Source )"
            }
        }
        $script:op = $cmd.Source
    }
    return $script:op
}

# Tests whether a winfiles profile stub (Documents\PowerShell\*.ps1) has been altered: true unless
# it still has the shape winfiles writes, its "# Managed by winfiles" header first and nothing
# after the line that loads ~/.config/powershell. Installers append to $PROFILE, which is one of
# these stubs, so an extra line at the end is the usual change. Blank lines are ignored.
# Edits in the middle aren't caught; winfiles' own DSC test covers those.
# A missing file is false: not every host uses winfiles.
function Test-ProfileStubAltered([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return $false
    }
    $lines = @(Get-Content -LiteralPath $Path | Where-Object { $_.Trim() })
    # the last line must be the one that loads the real profile: if (Test-Path <profile>) { . <profile> }
    -not ($lines.Count -ge 2 -and
        $lines[0] -like '# Managed by winfiles*' -and
        $lines[-1] -match '^\s*if \(Test-Path .+\) \{ \. .+ \}\s*$')
}

Export-ModuleMember -Function * -Alias *
