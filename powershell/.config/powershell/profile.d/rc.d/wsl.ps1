if ( (Test-Command wslinfo) -and (Test-Command cmd.exe) ) { & {
    $WinPaths = @(
        'ProgramData'
    # user profile paths
        'ALLUSERSPROFILE'
        'USERPROFILE'
        'APPDATA'
        'LOCALAPPDATA'
        'OneDrive'
    # Program Files
        'ProgramFiles'
        'ProgramW6432'
        'CommonProgramFiles'
        'CommonProgramW6432'
    # Program Files (x86)
        'ProgramFiles(x86)'
        'CommonProgramFiles(x86)'
    )

    # get all env variable info in one pass
    ($null | cmd.exe /c set 2> $null) | % {
        # split into k,v pairs
        $key, $value = $_.Split('=', 2)
        # check if the key is a path we want
        if ($key -in $WinPaths -and $value) {
            # set env var
            Set-Item -LiteralPath "env:$key" -Value (wslpath -u $value)
        }
    }

    # sh can't use names with parentheses, so wsl.zsh sets these W32 names instead.
    # Set them here too, alongside the (x86) names, so scripts can use either.
    @{
        'ProgramFiles(x86)'       = 'ProgramFilesW32'
        'CommonProgramFiles(x86)' = 'CommonProgramFilesW32'
    }.GetEnumerator() | % {
        $value = [Environment]::GetEnvironmentVariable($_.Name)
        if ($value) {
            Set-Item -LiteralPath "env:$( $_.Value )" -Value $value
        }
    }
} }
