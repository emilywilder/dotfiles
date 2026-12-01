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
