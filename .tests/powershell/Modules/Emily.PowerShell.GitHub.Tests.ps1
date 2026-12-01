# The gh wrapper, with op and gh replaced by stubs: nothing here talks to 1Password or GitHub

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot .. TestHelpers.psm1) -Force
    $savedModulePath = Use-RepoModulePath
    $savedPath = $env:PATH
    Import-Module (Join-Path (Get-RepoModulePath) Emily.PowerShell.GitHub) -Force

    # The wrapper only needs gh's path, which it hands to op
    $bin = Join-Path $TestDrive bin
    $ghStub = New-StubCommand -Directory $bin -Name gh
    $env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH

    # Stub op: records what it was given and what it could see, instead of running gh
    $opStub = Join-Path $TestDrive op.ps1
    Set-Content -LiteralPath $opStub -Value @'
$global:FakeOpCalls += , [pscustomobject]@{
    Args         = @($args)
    GH_TOKEN     = $env:GH_TOKEN
    GITHUB_TOKEN = $env:GITHUB_TOKEN
    OpRefs       = @(Get-ChildItem Env: | Where-Object Value -like '*op://*' | ForEach-Object Name)
    Input        = @($input)
}
if ($global:FakeOpFail) { throw 'op failed' }
'@
}

AfterAll {
    $env:PATH = $savedPath
    $env:PSModulePath = $savedModulePath
    Remove-Module Emily.PowerShell.GitHub -ErrorAction Ignore
}

Describe 'gh wrapper' -Tag Unit {
    BeforeEach {
        $global:FakeOpCalls = @()
        $global:FakeOpFail = $false
        Remove-Item Env:GH_TOKEN, Env:GITHUB_TOKEN, Env:TEST_OTHER_OP_REF -ErrorAction Ignore
        Mock Get-TrustedOp -ModuleName Emily.PowerShell.GitHub { $opStub }
    }

    AfterAll {
        Remove-Variable FakeOpCalls, FakeOpFail -Scope Global -ErrorAction Ignore
        Remove-Item Env:GH_TOKEN, Env:GITHUB_TOKEN, Env:TEST_OTHER_OP_REF -ErrorAction Ignore
    }

    It 'runs gh through op run with its arguments' {
        gh pr list
        $FakeOpCalls.Count | Should -Be 1
        $FakeOpCalls[0].Args | Should -Be @('run', '--', $ghStub, 'pr', 'list')
    }

    It 'gives op only an op:// reference for GH_TOKEN, never a token' {
        gh pr list
        $FakeOpCalls[0].GH_TOKEN | Should -BeLike 'op://*'
    }

    It 'removes GH_TOKEN afterwards' {
        gh pr list
        Test-Path Env:GH_TOKEN | Should -BeFalse
    }

    It 'passes piped input to op' {
        'line 1', 'line 2' | gh issue create
        $FakeOpCalls[0].Input | Should -Be @('line 1', 'line 2')
    }

    It 'removes a stray <_> with a warning' -ForEach 'GH_TOKEN', 'GITHUB_TOKEN' {
        Set-Item "Env:$_" 'not-from-1password'
        $warnings = @(gh pr list 3>&1 | Where-Object { $_ -is [System.Management.Automation.WarningRecord] })
        $warnings.Message | Should -BeLike "Removed $_ from the environment*"
        $FakeOpCalls[0].GITHUB_TOKEN | Should -BeNullOrEmpty
        $FakeOpCalls[0].GH_TOKEN | Should -BeLike 'op://*'
        Test-Path "Env:$_" | Should -BeFalse
    }

    It 'removes a stray token even when op is rejected' {
        Mock Get-TrustedOp -ModuleName Emily.PowerShell.GitHub { throw 'untrusted op: x' }
        $env:GH_TOKEN = 'not-from-1password'
        { gh pr list 3>$null } | Should -Throw 'untrusted op: x'
        Test-Path Env:GH_TOKEN | Should -BeFalse
    }

    It 'hides other op:// references from op run and restores them' {
        $env:TEST_OTHER_OP_REF = 'op://Private/other/token'
        gh pr list
        $FakeOpCalls[0].OpRefs | Should -Be @('GH_TOKEN')
        $env:TEST_OTHER_OP_REF | Should -Be 'op://Private/other/token'
    }

    It 'cleans up when op fails' {
        $global:FakeOpFail = $true
        $env:TEST_OTHER_OP_REF = 'op://Private/other/token'
        { gh pr list } | Should -Throw 'op failed'
        Test-Path Env:GH_TOKEN | Should -BeFalse
        $env:TEST_OTHER_OP_REF | Should -Be 'op://Private/other/token'
    }
}
