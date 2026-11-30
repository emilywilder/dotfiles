# env → [profile] → rc → login → logout
# :: Scope: $PROFILE.CurrentUserAllHosts
# :: Configuration for login shells
# > path variables

$_path = @(
# home based bin paths
    Join-Path $HOME bin
    Join-Path $HOME .local bin
    Join-Path $HOME .cargo bin
# home based pwsh scripts
    Join-Path $HOME .local share powershell Scripts
)

# macOS specific
if ($IsMacOS) {
    $_path += @(
    # MacPorts
        '/opt/local/bin'
        '/opt/local/sbin'
    # texlive
        '/Library/TeX/texbin'
    # JetBrains Toolbox
        Join-Path $HOME 'Library/Application Support/JetBrains/Toolbox/scripts'
    )
}

$_path = @(
# user specific paths
    $_path
# existing path without duplicates
$env:PATH -split [IO.Path]::PathSeparator | Where-Object { $_ -notin $_path }
)

# export path for child processes
$env:PATH = $_path -join [IO.Path]::PathSeparator

Remove-Variable _path
