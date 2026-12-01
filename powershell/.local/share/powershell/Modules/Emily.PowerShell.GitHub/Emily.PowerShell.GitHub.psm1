# Emily.PowerShell.GitHub Module

function gh {
    $real = (Get-Command gh -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source

    try {
        $env:GH_TOKEN = & (Get-TrustedOp) read "op://Private/znosqbt4fni7nbfg7u2fkoppfu/token"
        if (-not $env:GH_TOKEN) {
            throw "Failed to read the GitHub token from 1Password"
        }
        # use piped input if given
        if ($MyInvocation.ExpectingInput) {
            $input | & $real @args
        } else {
            & $real @args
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
