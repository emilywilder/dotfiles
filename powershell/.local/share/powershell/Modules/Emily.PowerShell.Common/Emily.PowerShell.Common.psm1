# Emily.PowerShell.Common Module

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
