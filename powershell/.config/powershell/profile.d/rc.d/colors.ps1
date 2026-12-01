$env:COLORTERM = 'truecolor'
$env:CLICOLOR = '1'

# set and export LS_COLORS with dircolors if available
if (Test-Command -Name dircolors) {
    $dc = Join-Path $env:XDG_CONFIG_HOME dircolors emily256.dircolors
    # output bourne shell LS_COLORS and join on newlines to make one string output
    # then match the output against the regex
    #  '(...)' is group 1
    #  [^']* is matches any character except for ', 0 or more times
    if ((dircolors -b $dc) -join "`n" -match "LS_COLORS='([^']*)'") {
        # save LS_COLORS as the value dircolors gave us in group 1
        $env:LS_COLORS = $Matches[1]
    }
    Remove-Variable dc
}

# eza
if (Test-Command -Name eza) {
    $env:EZA_CONFIG_DIR = Join-Path $env:XDG_CONFIG_HOME eza
    # ignore LS_COLORS when using a theme
    if (Test-Path (Join-Path $env:EZA_CONFIG_DIR theme.yml) -PathType Leaf) {
        Remove-Item Env:LS_COLORS -ErrorAction Ignore
    }
}
