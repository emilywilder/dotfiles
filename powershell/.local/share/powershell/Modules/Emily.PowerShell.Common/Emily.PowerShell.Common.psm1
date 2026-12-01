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

Export-ModuleMember -Function * -Alias *
