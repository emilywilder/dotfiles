# Emily.PowerShell.Aliases Module
# Emily's custom command aliases

# Removes a built-in alias so a function of the same name can take its place
# (aliases take precedence over functions during command lookup)
# [AI:Claude]
function Remove-BuiltinAlias([string]$Name) {
    Remove-Item -Path "alias:$Name" -Force -ErrorAction Ignore
    Remove-Alias -Name $Name -Scope Global -Force -ErrorAction Ignore
}

# Test if a command exists
function Test-Command([string]$Name) {
    [bool](Get-Command -CommandType Application -Name $Name -ErrorAction Ignore)
}

# ls
if (Test-Command -Name eza) {
    # eza

    # :: use eza for ls and show icons
    Remove-BuiltinAlias -Name ls
    function ls { eza --icons=auto @args }

    # :: quick long list
    function l { ls -lhM --git @args }

    # :: long list of directories
    function lsd { l -D @args }

    # :: long list sorted by size
    function lss { l --sort=size --color-scale=size @args }

    # :: long list sorted by mtime
    function lst { l --sort=date --color-scale=age @args }
} else {
    # PowerShell approximations

    # :: quick long list
    Set-Alias -Name l -Value Get-ChildItem

    # :: long list of directories
    function lsd { Get-ChildItem -Directory @args }

    # :: long list sorted by size
    function lss { Get-ChildItem -File @args | Sort-Object Length }

    # :: long list sorted by mtime
    function lst { Get-ChildItem -File @args | Sort-Object LastWriteTime }
}

# Windows specific aliases
if ($IsWindows) {
    $scoopRoot = $env:SCOOP ?? (Join-Path $HOME scoop)
    # find
    $scoopFind = Join-Path $scoopRoot shims find.exe
    if (Test-Path $scoopFind -PathType Leaf) {
        Set-Alias -Name find -Value $scoopFind
    }
}

# shorthand for a better vi (aka: vi aye aye^H^H^H:q!)
if (Test-Command -Name nvim) {
    Set-Alias -Name vi -Value nvim
} elseif (Test-Command -Name vim) {
    Set-Alias -Name vi -Value vim
}

# use unified and colored diff
$DiffCmd = Get-Command -CommandType Application -Name diff -ErrorAction Ignore | Select-Object -First 1
if ($DiffCmd) {
    Remove-BuiltinAlias -Name diff
    function diff { & $DiffCmd.Source -u --color @args }
}

Export-ModuleMember -Function * -Alias *

$ExecutionContext.SessionState.Module.OnRemove = {
    if ($IsWindows) {
        Set-Alias ls Get-ChildItem -Scope Global
        Set-Alias diff Compare-Object -Scope Global
    }
}
