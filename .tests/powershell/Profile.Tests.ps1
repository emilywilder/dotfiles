# Loads the repo's profile.ps1 in a separate pwsh with a throwaway home folder.
# Real tools (oh-my-posh, atuin, fzf, ...) still run if they're installed, but they
# find no config there, so this checks the profile's own behavior, not your setup.

# home-manager (rc.d/home-manager.ps1) resets the XDG folders to the real home, so the throwaway
# home can't be checked on a machine that has its hm-session-vars.sh. Defined here, not in
# BeforeAll, because -Skip is evaluated when the tests are discovered.
$hasHomeManager = -not $IsWindows -and
    (Test-Path "/etc/profiles/per-user/$([Environment]::UserName)/etc/profile.d/hm-session-vars.sh")

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot TestHelpers.psm1) -Force

    # Globals the tools' generated init scripts create; they must stay global for the tools to work
    $toolVariables = @(
        'currentAction', 'hook'                  # direnv
        '__glowCompleterBlock'                   # glow completion
        'LASTEXITCODE'                           # any native command
        'Matches'                                # PowerShell sets it on every -match
    )
    $toolVariablePatterns = @('_omp*', '__mise_*')   # oh-my-posh, mise

    # PATH-style entries that appear more than once (ignoring a trailing separator, and case on Windows)
    function Get-DuplicatePathEntry([string[]]$Entries) {
        $Entries | Where-Object { $_ } | ForEach-Object { $_.TrimEnd('/', '\') } |
            Group-Object -CaseSensitive:(-not $IsWindows) | Where-Object Count -gt 1 | ForEach-Object Name
    }

    function Get-LeakedVariable($Summary) {
        $Summary.NewVariables | Where-Object {
            $name = $_
            $name -notin $toolVariables -and -not ($toolVariablePatterns | Where-Object { $name -like $_ })
        }
    }
}

Describe 'profile.ps1 in an interactive shell' -Tag Profile {
    BeforeAll {
        $homePath = Join-Path $TestDrive home
        $summary = Invoke-ProfileInChild -HomePath $homePath -Interactive
    }

    It 'counts as interactive' {
        $summary.Interactive | Should -BeTrue
    }

    It 'loads without errors' {
        $summary.Errors | Should -BeNullOrEmpty
    }

    It 'prints nothing (N1)' {
        $summary.OutputCount | Should -Be 0
    }

    It 'leaks no variables of its own (N5-N7)' {
        Get-LeakedVariable $summary | Should -BeNullOrEmpty
    }

    It 'sets the XDG folders under $HOME' -Skip:$hasHomeManager {
        $summary.Env.XDG_DATA_HOME | Should -Be (Join-Path $homePath .local share)
        $summary.Env.XDG_CONFIG_HOME | Should -Be (Join-Path $homePath .config)
        $summary.Env.XDG_STATE_HOME | Should -Be (Join-Path $homePath .local state)
        $summary.Env.XDG_CACHE_HOME | Should -Be (Join-Path $homePath .cache)
    }

    It 'gets Test-Command from Emily.PowerShell.Common' {
        $summary.TestCommandFrom | Should -Be 'Emily.PowerShell.Common'
    }

    It 'imports <_>' -ForEach 'Emily.PowerShell.Aliases', 'Emily.PowerShell.Functions', 'Emily.PowerShell.GitHub', 'Emily.PowerShell.Claude' {
        $summary.Modules | Should -Contain $_
    }

    It 'puts ~/bin and ~/.local/bin on PATH' {
        $summary.Path | Should -Contain (Join-Path $homePath bin)
        $summary.Path | Should -Contain (Join-Path $homePath .local bin)
    }

    It 'leaves no empty PATH entries' {
        @($summary.Path | Where-Object { -not $_ }).Count | Should -Be 0
    }

    It 'leaves no duplicate PATH entries' {
        Get-DuplicatePathEntry $summary.Path | Should -BeNullOrEmpty
    }

    It 'binds Tab' {
        $summary.Keys.Tab | Should -Not -BeNullOrEmpty
    }

    It 'binds Ctrl+R to atuin' -Skip:(-not (Get-Command atuin -CommandType Application -ErrorAction Ignore)) {
        $summary.Keys.CtrlR | Should -BeLike '*Atuin*'
    }

    It 'binds Ctrl+T to fzf' -Skip:(-not (Get-Command fzf -CommandType Application -ErrorAction Ignore) -or -not (Get-Module PSFzf -ListAvailable)) {
        $summary.Keys.CtrlT | Should -BeLike '*Fzf*'
    }

    It 'registers the logout hook' {
        $summary.LogoutRegistered | Should -BeTrue
    }

    It 'makes ls a function again after re-importing Emily.PowerShell.Aliases (N2)' -Skip:(-not (Get-Command eza -CommandType Application -ErrorAction Ignore)) {
        $summary.Ls.AfterLoad | Should -Be 'Function'
        $summary.Ls.AfterReimport | Should -Be 'Function'
    }

    It 'restores the built-in ls alias when Emily.PowerShell.Aliases is removed' -Skip:(-not $IsWindows -or -not (Get-Command eza -CommandType Application -ErrorAction Ignore)) {
        $summary.Ls.AfterRemove | Should -Be 'Alias'
    }
}

Describe 'profile.ps1 started from a shell where mise is active' -Tag Profile -Skip:(-not (Get-Command mise -CommandType Application -ErrorAction Ignore)) {
    # A child shell inherits __MISE_ORIG_PATH, duplicates included, and mise activate
    # rebuilds PATH from it. Give it every entry twice.
    BeforeAll {
        $homePath = Join-Path $TestDrive home-mise
        $doubled = (@($env:PATH -split [IO.Path]::PathSeparator) * 2) -join [IO.Path]::PathSeparator
        $summary = Invoke-ProfileInChild -HomePath $homePath -Interactive -Environment @{ __MISE_ORIG_PATH = $doubled }
    }

    It 'loads without errors' {
        $summary.Errors | Should -BeNullOrEmpty
    }

    It 'removes the duplicates from __MISE_ORIG_PATH' {
        Get-DuplicatePathEntry ($summary.Env.__MISE_ORIG_PATH -split [IO.Path]::PathSeparator) | Should -BeNullOrEmpty
    }

    It 'leaves no duplicate PATH entries after mise activates' {
        Get-DuplicatePathEntry $summary.Path | Should -BeNullOrEmpty
    }
}

Describe 'logout.ps1 at shell exit (N6)' -Tag Profile {
    # Each test loads a copy of the profile with its own logout.ps1. The logout script
    # writes to $env:LOGOUT_MARKER, which the child inherits from here.
    BeforeAll {
        function Invoke-Logout {
            param([string]$Name, [object]$Logout, [string]$AfterLoad, [switch]$Interactive)
            $profilePath = Copy-RepoProfile -Destination (Join-Path $TestDrive "$Name-profile")
            $logoutPath = Join-Path (Split-Path $profilePath) profile.d logout.ps1
            if ($null -eq $Logout) { Remove-Item -LiteralPath $logoutPath } else { Set-Content -LiteralPath $logoutPath -Value $Logout }
            $marker = Join-Path $TestDrive "$Name-marker.txt"
            $summary = Invoke-ProfileInChild -HomePath (Join-Path $TestDrive "$Name-home") -ProfilePath $profilePath `
                -Interactive:$Interactive -AfterLoad $AfterLoad -Environment @{ LOGOUT_MARKER = $marker }
            [pscustomobject]@{
                Summary = $summary
                Marker  = (Test-Path -LiteralPath $marker) ? (Get-Content -LiteralPath $marker -Raw).Trim() : $null
            }
        }
        $markerLogout = 'Set-Content -LiteralPath $env:LOGOUT_MARKER -Value "logout ran"; "said goodbye"'
    }

    It 'runs logout.ps1 when an interactive shell exits' {
        $run = Invoke-Logout -Name runs -Logout $markerLogout -Interactive
        $run.Summary.Errors | Should -BeNullOrEmpty
        $run.Marker | Should -Be 'logout ran'
    }

    It 'shows what logout.ps1 outputs' {
        $run = Invoke-Logout -Name output -Logout $markerLogout -Interactive
        $run.Summary.Console | Should -Contain 'said goodbye'
    }

    It 'runs a logout.ps1 created after the shell started' {
        $create = "Set-Content -LiteralPath (Join-Path '$(Join-Path $TestDrive late-profile profile.d)' logout.ps1) -Value '$($markerLogout -replace "'", "''")'"
        $run = Invoke-Logout -Name late -Logout $null -AfterLoad $create -Interactive
        $run.Marker | Should -Be 'logout ran'
    }

    It 'does nothing at exit when there is no logout.ps1' {
        $run = Invoke-Logout -Name missing -Logout $null -Interactive
        $run.Summary.Errors | Should -BeNullOrEmpty
        ($run.Summary.Console -join "`n") | Should -Not -BeLike '*Logout failed*'
    }

    It 'reports a logout.ps1 that fails' {
        $run = Invoke-Logout -Name fails -Logout "throw 'logout broke'" -Interactive
        ($run.Summary.Console -join "`n") | Should -BeLike '*Logout failed:*logout broke*'
    }

    It 'does not run logout.ps1 when a non-interactive shell exits' {
        $run = Invoke-Logout -Name noninteractive -Logout $markerLogout
        $run.Marker | Should -BeNullOrEmpty
    }
}

Describe 'profile.ps1 in a non-interactive shell' -Tag Profile {
    BeforeAll {
        $homePath = Join-Path $TestDrive home-noninteractive
        $summary = Invoke-ProfileInChild -HomePath $homePath
    }

    It 'does not count as interactive' {
        $summary.Interactive | Should -BeFalse
    }

    It 'loads without errors' {
        $summary.Errors | Should -BeNullOrEmpty
    }

    It 'prints nothing' {
        $summary.OutputCount | Should -Be 0
    }

    It 'leaks no variables' {
        Get-LeakedVariable $summary | Should -BeNullOrEmpty
    }

    It 'still sets the environment (env.ps1 and profile.d/profile.ps1)' {
        $summary.Env.XDG_CONFIG_HOME | Should -Be (Join-Path $homePath .config)
        $summary.Path | Should -Contain (Join-Path $homePath bin)
    }

    It 'skips the interactive setup (rc.ps1, login.ps1, logout)' {
        $summary.Modules | Should -Not -Contain 'Emily.PowerShell.Aliases'
        $summary.LogoutRegistered | Should -BeFalse
    }
}
