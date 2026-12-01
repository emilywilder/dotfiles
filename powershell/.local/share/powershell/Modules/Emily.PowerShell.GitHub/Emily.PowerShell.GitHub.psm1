# Emily.PowerShell.GitHub Module

function gh {
    $real = (Get-Command gh -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source

    # GitHub tokens only ever come from 1Password. One already in the environment
    # came from somewhere else (a file, a leaked export), so drop it rather than let gh or children see it.
    # Done before Get-TrustedOp so a stray token is removed even when op is rejected.
    foreach ($name in 'GH_TOKEN', 'GITHUB_TOKEN') {
        if (Test-Path "Env:$name") {
            Write-Warning "Removed $name from the environment: GitHub tokens must come from 1Password"
            Remove-Item "Env:$name"
        }
    }

    $op = Get-TrustedOp

    # op run resolves every op:// reference in its environment and passes all of them to the child.
    # Hide the others (e.g. ASK_COPILOT_OP_REF) so gh gets only its own token, and a broken
    # reference elsewhere can't make gh fail. References aren't secrets, so they're restored afterwards.
    $hidden = @{}
    try {
        foreach ($var in Get-ChildItem Env: | Where-Object Value -like '*op://*') {
            $hidden[$var.Name] = $var.Value
            Remove-Item "Env:$($var.Name)"
        }

        # Only the op:// reference is set here; op run resolves it inside the child,
        # so the token never enters this process's environment or memory
        $env:GH_TOKEN = "op://Private/znosqbt4fni7nbfg7u2fkoppfu/token"
        # if we want controlling terminal output, add `--no-masking` to $argv after 'run'
        $argv = @('run', '--', $real) + $args
        # use piped input if given
        if ($MyInvocation.ExpectingInput) {
            $input | & $op @argv
        } else {
            & $op @argv
        }
    }
    finally {
        Remove-Item Env:GH_TOKEN -ErrorAction Ignore
        foreach ($name in $hidden.Keys) {
            Set-Item "Env:$name" $hidden[$name]
        }
    }
}

Export-ModuleMember -Function * -Alias *
