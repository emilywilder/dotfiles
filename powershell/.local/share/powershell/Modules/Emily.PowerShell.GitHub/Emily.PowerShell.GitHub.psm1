# Emily.PowerShell.GitHub Module

# security check op before trusting it
$script:op = Get-Command op -CommandType Application | Select-Object -First 1
if ($IsWindows) {
    $sig = Get-AuthenticodeSignature $script:op.Source
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'AgileBits') {
        throw "untrusted op: $($script:op.Source)"
    }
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
        $env:GH_TOKEN = & $script:op.Source read "op://Private/znosqbt4fni7nbfg7u2fkoppfu/token"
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
