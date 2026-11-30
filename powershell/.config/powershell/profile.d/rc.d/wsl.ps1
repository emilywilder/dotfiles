if (Test-Command -Name wslinfo) {
    function Get-WindowsPathFromEnv ([String]$Name) {
        wslpath -u (cmd.exe /c "echo %${Name}%" 2>$null).Trim()
    }

    $EnvPaths = @(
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

    foreach ($Path in $EnvPaths) {
        Set-Item -LiteralPath "env:$Path" -Value (Get-WindowsPathFromEnv -Name $Path)
    }
}
