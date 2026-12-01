# Emily.PowerShell.GitHub Module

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

# Test if a command exists
function Test-Command([string]$Name) {
    [bool](Get-Command -CommandType Application -Name $Name -ErrorAction Ignore)
}

function gh {
    $real = Get-Command gh -CommandType Application -ErrorAction Stop | Select-Object -First 1
    if (-not $real) {
        throw "GitHub CLI ('gh') was not found"
    }

    try {
        $env:GH_TOKEN = & (Get-TrustedOp) read "op://Private/znosqbt4fni7nbfg7u2fkoppfu/token"
        if (-not $env:GH_TOKEN) {
            throw "Failed to read the GitHub token from 1Password"
        }
        # use piped input if given
        if ($MyInvocation.ExpectingInput) {
            $input | & $real.Source @args
        } else {
            & $real.Source @args
        }
        if (-not $?) {
            throw "gh exited unsuccessfully"
        }
    }
    catch {
        Write-Error $_
    }
    finally {
        Remove-Item Env:GH_TOKEN -ErrorAction SilentlyContinue
    }
}

Export-ModuleMember -Function * -Alias *
