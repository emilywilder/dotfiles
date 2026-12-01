# Emily.PowerShell.GitHub Module

function gh {
    $real = (Get-Command gh -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source

    $op = Get-TrustedOp

    try {
        # Only the op:// reference is set here; op run resolves it inside the child,
        # so the token never enters this process's environment or memory
        $env:GH_TOKEN = "op://Private/znosqbt4fni7nbfg7u2fkoppfu/token"
        $argv = @('run', '--', $real) + $args
        # use piped input if given
        if ($MyInvocation.ExpectingInput) {
            $input | & $op @argv
        } else {
            & $op @argv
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
