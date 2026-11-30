$env:COLORTERM = 'truecolor'
$env:CLICOLOR = '1'

if (Test-Command -Name eza) {
    $env:EZA_CONFIG_DIR = Join-Path $env:XDG_CONFIG_HOME eza
    # ignore LS_COLORS when using a theme
    if (Test-Path (Join-Path $env:EZA_CONFIG_DIR theme.yml) -PathType Leaf) {
        Remove-Item Env:LS_COLORS -ErrorAction Ignore
    }
}
