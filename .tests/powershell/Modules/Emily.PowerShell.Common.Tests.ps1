BeforeAll {
    Import-Module (Join-Path $PSScriptRoot .. TestHelpers.psm1) -Force
    $savedModulePath = Use-RepoModulePath
    $savedPath = $env:PATH
    Import-Module (Join-Path (Get-RepoModulePath) Emily.PowerShell.Common) -Force

    $bin = Join-Path $TestDrive bin
    $null = New-StubCommand -Directory $bin -Name fake-tool
    $env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
}

AfterAll {
    $env:PATH = $savedPath
    $env:PSModulePath = $savedModulePath
    Remove-Module Emily.PowerShell.Common -ErrorAction Ignore
}

Describe 'Test-Command' -Tag Unit {
    It 'finds a program on PATH' {
        Test-Command fake-tool | Should -BeTrue
    }

    It 'returns false for a missing program' {
        Test-Command definitely-not-installed-xyz | Should -BeFalse
    }

    It 'ignores functions and aliases, which are not programs' {
        function global:fake-function-xyz { }
        Set-Alias -Name fake-alias-xyz -Value Get-ChildItem -Scope Global
        try {
            Test-Command fake-function-xyz | Should -BeFalse
            Test-Command fake-alias-xyz | Should -BeFalse
        } finally {
            Remove-Item Function:fake-function-xyz, Alias:fake-alias-xyz
        }
    }
}

Describe 'Test-InteractiveShell' -Tag Unit {
    It 'is true when PSReadLine is loaded' {
        Mock Get-Module -ModuleName Emily.PowerShell.Common -ParameterFilter { $Name -eq 'PSReadLine' } { [pscustomobject]@{ Name = 'PSReadLine' } }
        Test-InteractiveShell | Should -BeTrue
    }

    It 'is false when PSReadLine is not loaded' {
        Mock Get-Module -ModuleName Emily.PowerShell.Common -ParameterFilter { $Name -eq 'PSReadLine' } { }
        Test-InteractiveShell | Should -BeFalse
    }
}

Describe 'Get-ProfileStubProblem' -Tag Unit {
    BeforeAll {
        # The stubs as winfiles writes them (dsc/modules/home/powershell.dsc.yaml)
        $currentHostStub = @'
# Managed by winfiles (dsc/modules/home/powershell.dsc.yaml): redirect $PROFILE to
# ~/.config/powershell
$PROFILE = & {
    $profileDir = Join-Path $HOME '.config/powershell'
    $currentUserCurrentHost = Join-Path $profileDir 'Microsoft.PowerShell_profile.ps1'
    $currentUserCurrentHost | Add-Member -PassThru -NotePropertyMembers ([ordered]@{
        AllUsersAllHosts       = $PROFILE.AllUsersAllHosts
        AllUsersCurrentHost    = $PROFILE.AllUsersCurrentHost
        CurrentUserAllHosts    = Join-Path $profileDir 'profile.ps1'
        CurrentUserCurrentHost = $currentUserCurrentHost
    })
}
if (Test-Path $PROFILE) { . $PROFILE }
'@
        $allHostsStub = @'
# Managed by winfiles (dsc/modules/home/powershell.dsc.yaml): redirect $PROFILE.CurrentUserAllHosts
# to ~/.config/powershell
if (Test-Path "$HOME/.config/powershell/profile.ps1") { . "$HOME/.config/powershell/profile.ps1" }
'@
        $atuinLine = 'atuin init powershell | Out-String | Invoke-Expression'

        function New-Stub([string]$Content) {
            $path = Join-Path $TestDrive "stub-$([guid]::NewGuid()).ps1"
            Set-Content -LiteralPath $path -Value $Content -NoNewline
            $path
        }
    }

    It 'accepts the <_> stub as winfiles writes it' -ForEach 'CurrentUserCurrentHost', 'CurrentUserAllHosts' {
        $content = ($_ -eq 'CurrentUserCurrentHost') ? $currentHostStub : $allHostsStub
        Get-ProfileStubProblem (New-Stub $content) | Should -BeNullOrEmpty
    }

    It 'ignores blank lines, including ones left at the end' {
        Get-ProfileStubProblem (New-Stub "`r`n$allHostsStub`r`n`r`n   `r`n") | Should -BeNullOrEmpty
    }

    It 'returns nothing for a missing file' {
        Get-ProfileStubProblem (Join-Path $TestDrive missing.ps1) | Should -BeNullOrEmpty
    }

    It 'reports a line an installer appended to the <_> stub' -ForEach 'CurrentUserCurrentHost', 'CurrentUserAllHosts' {
        $content = ($_ -eq 'CurrentUserCurrentHost') ? $currentHostStub : $allHostsStub
        Get-ProfileStubProblem (New-Stub "$content`r`n`r`n$atuinLine`r`n") |
            Should -Be 'has 1 line(s) added after the line that loads ~/.config/powershell'
    }

    It 'counts every appended line' {
        Get-ProfileStubProblem (New-Stub "$allHostsStub`n$atuinLine`n`$env:FOO = 1`n") |
            Should -Be 'has 2 line(s) added after the line that loads ~/.config/powershell'
    }

    It 'reports a stub without its winfiles header' {
        Get-ProfileStubProblem (New-Stub "$atuinLine`n$allHostsStub") |
            Should -Be 'does not start with its "# Managed by winfiles" header'
    }

    It 'reports an empty file' {
        Get-ProfileStubProblem (New-Stub '') | Should -Be 'does not start with its "# Managed by winfiles" header'
    }

    It 'reports a stub that no longer loads the real profile' {
        $content = ($allHostsStub -split '\r?\n' | Where-Object { $_ -notlike 'if (Test-Path*' }) -join "`n"
        Get-ProfileStubProblem (New-Stub $content) | Should -Be 'no longer loads ~/.config/powershell'
    }
}

Describe 'Get-TrustedOp' -Tag Unit {
    BeforeEach {
        # Forget the cached path between tests
        & (Get-Module Emily.PowerShell.Common) { $script:op = $null }
    }

    It 'throws when op is not installed' {
        Mock Get-Command -ModuleName Emily.PowerShell.Common -ParameterFilter { $Name -eq 'op' } { }
        { Get-TrustedOp } | Should -Throw '1Password CLI (op) not found'
    }

    It 'rejects an unsigned op' -Skip:(-not $IsWindows) {
        $fake = New-StubCommand -Directory (Join-Path $TestDrive unsigned) -Name op
        Mock Get-Command -ModuleName Emily.PowerShell.Common -ParameterFilter { $Name -eq 'op' } { [pscustomobject]@{ Source = $fake } }
        { Get-TrustedOp } | Should -Throw 'untrusted op:*'
    }

    It 'returns the path and looks it up only once' -Skip:$IsWindows {
        # Off Windows there is no signature check, so a stub is accepted
        $fake = New-StubCommand -Directory (Join-Path $TestDrive trusted) -Name op
        Mock Get-Command -ModuleName Emily.PowerShell.Common -ParameterFilter { $Name -eq 'op' } { [pscustomobject]@{ Source = $fake } }
        Get-TrustedOp | Should -Be $fake
        Get-TrustedOp | Should -Be $fake
        Should -Invoke Get-Command -ModuleName Emily.PowerShell.Common -ParameterFilter { $Name -eq 'op' } -Times 1 -Exactly
    }

    It 'accepts the installed, AgileBits-signed op and looks it up only once' -Skip:(-not $IsWindows -or -not (Get-Command op -CommandType Application -ErrorAction Ignore)) {
        $real = (Get-Command op -CommandType Application | Select-Object -First 1).Source
        Mock Get-Command -ModuleName Emily.PowerShell.Common -ParameterFilter { $Name -eq 'op' } { [pscustomobject]@{ Source = $real } }
        Get-TrustedOp | Should -Be $real
        Get-TrustedOp | Should -Be $real
        Should -Invoke Get-Command -ModuleName Emily.PowerShell.Common -ParameterFilter { $Name -eq 'op' } -Times 1 -Exactly
    }
}
