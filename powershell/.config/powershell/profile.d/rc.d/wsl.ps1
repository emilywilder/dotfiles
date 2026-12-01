if ( (Test-Command wslinfo) -and (Test-Command cmd.exe) ) {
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
    (cmd.exe /c set 2>$null) | % {
        # split into k,v pairs
        $key, $value = $_.Split('=', 2)
        # check if the key is a path we want
        if ($key -in $WinPaths -and $value) {
            # set env var
            Set-Item -LiteralPath "env:$key" -Value (wslpath -u $value)
        }
    }
    Remove-Variable key, value, WinPaths
}
