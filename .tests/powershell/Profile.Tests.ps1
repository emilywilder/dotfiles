# Loads the repo's profile.ps1 in a separate pwsh with a throwaway home folder.
# Real tools (oh-my-posh, atuin, fzf, ...) still run if they're installed, but they
# find no config there, so this checks the profile's own behavior, not your setup.

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot TestHelpers.psm1) -Force

    # Globals the tools' generated init scripts create; they must stay global for the tools to work
    $toolVariables = @(
        'currentAction', 'hook'                  # direnv
        '__glowCompleterBlock'                   # glow completion
        'LASTEXITCODE'                           # any native command
    )
    $toolVariablePatterns = @('_omp*', '__mise_*')   # oh-my-posh, mise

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

    It 'sets the XDG folders under $HOME' {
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

    It 'leaves no duplicate or empty PATH entries' {
        $trimmed = $summary.Path | ForEach-Object { $_.TrimEnd('/', '\') }
        $trimmed | Where-Object { -not $_ } | Should -BeNullOrEmpty
        $unique = if ($IsWindows) { $trimmed | Sort-Object -Unique } else { $trimmed | Sort-Object -Unique -CaseSensitive }
        @($unique).Count | Should -Be @($trimmed).Count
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
