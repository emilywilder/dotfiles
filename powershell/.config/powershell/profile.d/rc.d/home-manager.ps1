# [AI:Claude] with my own comments
# home-manager doesn't exist for windows, so run on *nix platforms
if (-not $IsWindows) {
    # path to `hm-session-vars.sh` for home-manager used as a NixOS or nix-darwin module (useUserPackages = true)
    # standalone is in `~/.nix-profile/etc/profile.d/hm-session-vars.sh`
    $hm = "/etc/profiles/per-user/$( [Environment]::UserName )/etc/profile.d/hm-session-vars.sh"
    if (Test-Path $hm) {
        # `sh -c '. "$1"' sh $hm` is an inline script that takes sh and $hm as its args (argv 0 and 1)
        # which uses sh to source the path to `hm-session-vars.sh`
        # then uses `env -0` to output the sourced env using NUL chars
        # -join "`n" and -split "`0" uses pwsh to handle variables that have newlines as part of the values
        (((sh -c '. "$1" && env -0' sh $hm) -join "`n") -split "`0") |
                # because of the NUL splitting we have to check each entry ( $_ )
                Where-Object { $_ } | ForEach-Object {
                    # split the line by the equal char into two fields
                    $name, $value = $_ -split '=', 2
                    # if the env doesn't have this env var with this value
                    if ([Environment]::GetEnvironmentVariable($name) -cne $value) {
                        # define it
                        Set-Item -LiteralPath "env:$name" -Value $value
                    }
                }
    }
    Remove-Variable hm -ErrorAction Ignore
}
