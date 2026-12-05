# Unit tests for Start-ClaudeBox. Nothing real is called: 1Password, gh, wsl and GitHub are all
# faked, and the app's private key is a throwaway generated for the run.
# The tests only look at what leaves the module (programs, web requests, the environment),
# so they don't depend on how Start-ClaudeBox is written inside. The S numbers are the review's.
# [AI:Claude]

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot .. TestHelpers.psm1) -Force
    $savedModulePath = Use-RepoModulePath
    Import-Module (Join-Path (Get-RepoModulePath) Emily.PowerShell.Claude) -Force

    $global:ClaudeBoxRsa = [Security.Cryptography.RSA]::Create(2048)

    # Records a call to a faked program, with the environment it would have inherited.
    # A real program never sees a $null argument (splatting an unset array gives one), so it's dropped.
    function global:Add-FakeCall([string]$Program, [object[]]$Arguments) {
        $global:ClaudeBoxCalls.Add([pscustomobject]@{
            Program = $Program
            Args    = @($Arguments | Where-Object { $null -ne $_ } | ForEach-Object { "$_" })
            WSLENV  = $env:WSLENV
            GhToken = $env:GH_TOKEN
        })
    }

    # 1Password. 'op' is the one the tests say is trusted, 'path-op' is whatever is on PATH.
    function global:Invoke-FakeOp([string]$Program, [object[]]$Arguments) {
        Add-FakeCall $Program $Arguments
        $global:LASTEXITCODE = 0
        $line = "$Arguments"
        if ($line -like 'document get*') { $global:ClaudeBoxRsa.ExportRSAPrivateKeyPem() -split "`n" }
        elseif ($line -like '*/App ID') { '123' }
        elseif ($line -like '*/Installation ID') { '456' }
        elseif ($global:ClaudeBoxFailClaudeToken) { $global:LASTEXITCODE = 1 }    # fails like op: no output
        else { 'claude-oauth-test' }
    }

    function global:Invoke-FakeGh([object[]]$Arguments) {
        Add-FakeCall gh $Arguments
        if ("$Arguments" -like 'token generate*') {
            $global:ClaudeBoxIssued++
            '{"token":"ghs_test"}'
        }
    }

    function global:Invoke-FakeWsl([object[]]$Arguments) {
        Add-FakeCall wsl $Arguments
        if ($global:ClaudeBoxFailWsl) { throw 'wsl broke' }
        # The clone is the call that runs sh -c; it fails like a program, with an exit code
        $global:LASTEXITCODE = ($global:ClaudeBoxFailClone -and $Arguments -contains '-c') ? 1 : 0
    }

    # A function wins over a program of the same name, so these catch calls by name
    foreach ($name in 'wsl', 'wsl.exe') { Set-Item "function:global:$name" { Invoke-FakeWsl $args } }
    foreach ($name in 'gh', 'gh.exe') { Set-Item "function:global:$name" { Invoke-FakeGh $args } }
    foreach ($name in 'op', 'op.exe') { Set-Item "function:global:$name" { Invoke-FakeOp path-op $args } }

    function Get-Call([string]$Program) { $global:ClaudeBoxCalls | Where-Object Program -eq $Program }

    # The App ID and Installation ID aren't secrets, so they may be read from 1Password (faked
    # as 123 and 456) or written into the module. Either way they must be positive integers.
    function Assert-AppIdentifier([string]$Field, [string]$Fake, [string]$Actual) {
        if (Get-Call op | Where-Object { "$($_.Args)" -like "*/$Field" }) { $Actual | Should -Be $Fake }
        else { $Actual | Should -Match '^[1-9][0-9]*\z' }
    }

    function Test-Revoked {
        [bool](@($global:ClaudeBoxRequests | Where-Object { $_.Method -eq 'Delete' -and $_.Uri -like '*/installation/token' }) +
            @(Get-Call gh | Where-Object { "$($_.Args)" -like 'token revoke*' }))
    }
}

AfterAll {
    $env:PSModulePath = $savedModulePath
    Remove-Module Emily.PowerShell.Claude, Emily.PowerShell.Common -ErrorAction Ignore
    foreach ($name in 'wsl', 'wsl.exe', 'gh', 'gh.exe', 'op', 'op.exe', 'Add-FakeCall', 'Invoke-FakeOp', 'Invoke-FakeGh', 'Invoke-FakeWsl') {
        Remove-Item "function:$name" -ErrorAction Ignore
    }
    $global:ClaudeBoxRsa.Dispose()
    Remove-Variable ClaudeBox* -Scope Global -ErrorAction Ignore
}

Describe 'Start-ClaudeBox' -Tag Unit {
    BeforeEach {
        $savedEnv = Save-Environment
        $env:WSLENV = 'EXISTING/p'
        Remove-Item Env:GH_TOKEN, Env:CLAUDE_CODE_OAUTH_TOKEN -ErrorAction Ignore

        # Keeps the status lines out of the test output
        Mock -ModuleName Emily.PowerShell.Claude Write-Host { }
        Mock -ModuleName Emily.PowerShell.Claude Write-Information { }

        $global:ClaudeBoxCalls = [Collections.Generic.List[object]]::new()
        $global:ClaudeBoxRequests = [Collections.Generic.List[object]]::new()
        $global:ClaudeBoxIssued = 0
        $global:ClaudeBoxFailClaudeToken = $false
        $global:ClaudeBoxFailWsl = $false
        $global:ClaudeBoxFailClone = $false
        $global:ClaudeBoxFailRevoke = $false

        # Programs looked up with Get-Command would otherwise be the real ones
        Mock -ModuleName Emily.PowerShell.Claude Get-Command { { Invoke-FakeGh $args } } -ParameterFilter { "$Name" -in 'gh', 'gh.exe' }
        Mock -ModuleName Emily.PowerShell.Claude Get-Command { { Invoke-FakeWsl $args } } -ParameterFilter { "$Name" -in 'wsl', 'wsl.exe' }
        Mock -ModuleName Emily.PowerShell.Claude Get-Command { { Invoke-FakeOp path-op $args } } -ParameterFilter { "$Name" -in 'op', 'op.exe' }
        Mock -ModuleName Emily.PowerShell.Claude Get-TrustedOp { { Invoke-FakeOp op $args } }

        Mock -ModuleName Emily.PowerShell.Claude Invoke-RestMethod {
            $global:ClaudeBoxRequests.Add([pscustomobject]@{ Method = "$Method"; Uri = "$Uri"; Headers = $Headers; Body = $Body })
            if ("$Method" -eq 'Post') {
                $global:ClaudeBoxIssued++
                [pscustomobject]@{ token = 'ghs_test' }
            }
            # The real cmdlet writes an error that the caller's error action decides about. The mock
            # runs in the test's scope and can't see Start-ClaudeBox's $ErrorActionPreference = 'Stop', so
            # it throws unless the call itself asked to carry on.
            elseif ("$Method" -eq 'Delete' -and $global:ClaudeBoxFailRevoke) {
                $message = 'Response status code does not indicate success: 503 (Service Unavailable).'
                $action = $PSBoundParameters['ErrorAction']
                if ($action -and "$action" -ne 'Stop') { Write-Error $message -ErrorAction $action }
                else { throw $message }
            }
        }
        Mock -ModuleName Emily.PowerShell.Claude Invoke-WebRequest { throw 'tests must not reach the network' }
    }

    AfterEach {
        Restore-Environment $savedEnv
    }

    Context 'what it does' {
        It 'launches claude in the repo, passing on the other arguments' {
            Start-ClaudeBox zz-test-repo --resume
            $launch = Get-Call wsl | Select-Object -Last 1
            $launch.Args | Should -Contain '/home/claude/code/zz-test-repo'
            $launch.Args | Should -Contain 'claude'
            $launch.Args | Should -Contain '--resume'
        }

        It 'gives wsl the GitHub token' {
            Start-ClaudeBox zz-test-repo
            (Get-Call wsl | Select-Object -Last 1).GhToken | Should -Be 'ghs_test'
        }

        It 'removes the tokens and revokes the GitHub one afterwards' {
            Start-ClaudeBox zz-test-repo
            # gone, not just empty
            Test-Path Env:GH_TOKEN | Should -BeFalse
            Test-Path Env:CLAUDE_CODE_OAUTH_TOKEN | Should -BeFalse
            Test-Revoked | Should -BeTrue
        }

        # Typed, as the -- form only works that way: PowerShell drops the -- itself
        It 'shows its help for <_>, and runs nothing' -ForEach '--help', '-- --help' {
            $help = & ([scriptblock]::Create("Start-ClaudeBox $_")) | Out-String
            $help | Should -BeLike '*Starts Claude Code in the claude-box WSL distro*'
            $global:ClaudeBoxCalls | Should -BeNullOrEmpty
            $global:ClaudeBoxRequests | Should -BeNullOrEmpty
        }
    }

    # Everything after the repo name is for claude, typed as you would at the prompt. Each case
    # is parsed from text, because a splatted array would reach Start-ClaudeBox as plain strings and
    # hide what PowerShell does with a typed -p. Long options always got through; short ones
    # could be taken by PowerShell: -p and -r were ambiguous, and -d and -v became -Debug and
    # -Verbose. A -- before the options stops that, and PowerShell drops the -- itself.
    Context "claude's options" {
        It 'passes <Typed> to claude unchanged' -ForEach @(
            @{ Typed = '';                  Expected = @() }
            @{ Typed = '-c';                Expected = @('-c') }
            @{ Typed = '-r';                Expected = @('-r') }
            @{ Typed = '-p hi';             Expected = @('-p', 'hi') }
            @{ Typed = "-p 'fix the bug'";  Expected = @('-p', 'fix the bug') }
            @{ Typed = '-d';                Expected = @('-d') }
            @{ Typed = '-v';                Expected = @('-v') }
            @{ Typed = '-c -d';             Expected = @('-c', '-d') }
            @{ Typed = '--resume';          Expected = @('--resume') }
            @{ Typed = '--model opus';      Expected = @('--model', 'opus') }
            @{ Typed = '-- -p hi';          Expected = @('-p', 'hi') }
            @{ Typed = '--help';            Expected = @('--help') }
        ) {
            & ([scriptblock]::Create("Start-ClaudeBox zz-test-repo $Typed"))
            $launch = Get-Call wsl | Select-Object -Last 1
            $i = [Array]::IndexOf($launch.Args, 'claude')
            $i | Should -BeGreaterThan -1
            $passed = @($launch.Args | Select-Object -Skip ($i + 1))
            $passed | Should -Be $Expected
            # the clone still got the repo name, so it wasn't taken for an option either
            (Get-Call wsl | Select-Object -First 1).Args | Should -Contain '/home/claude/code/zz-test-repo'
        }
    }

    # Helpers like New-GitHubAppToken turn the private key into a token, so only Start-ClaudeBox
    # is public. A loaded module exports only what both the manifest and Export-ModuleMember
    # allow, so each is checked on its own: either one alone would still hide the helper.
    Context 'exports' {
        It 'lists only Start-ClaudeBox in the manifest' {
            $psd1 = Join-Path (Get-RepoModulePath) Emily.PowerShell.Claude Emily.PowerShell.Claude.psd1
            @((Import-PowerShellDataFile $psd1).FunctionsToExport) | Should -Be @('Start-ClaudeBox')
        }

        # A new runspace keeps the direct import from replacing the module the other tests use
        It 'exports only Start-ClaudeBox when the .psm1 is imported directly' {
            $psm1 = Join-Path (Get-RepoModulePath) Emily.PowerShell.Claude Emily.PowerShell.Claude.psm1
            $ps = [powershell]::Create()
            try {
                $names = $ps.AddScript({
                    param($Path)
                    (Import-Module $Path -PassThru -ErrorAction Stop).ExportedCommands.Keys
                }).AddArgument($psm1).Invoke() | ForEach-Object { "$_" }
                $ps.Streams.Error | Should -BeNullOrEmpty
            } finally { $ps.Dispose() }
            @($names) | Should -Be @('Start-ClaudeBox')
        }
    }

    Context 'the private key (S1)' {
        It 'is never in the arguments of another program' {
            Start-ClaudeBox zz-test-repo
            Get-Call wsl | Should -Not -BeNullOrEmpty
            $exposed = foreach ($call in $global:ClaudeBoxCalls) {
                foreach ($arg in $call.Args) {
                    # as it is, or base64 encoded
                    $bytes = [byte[]]::new($arg.Length)
                    $length = 0
                    $decoded = [Convert]::TryFromBase64String($arg, $bytes, [ref]$length) ?
                        [Text.Encoding]::UTF8.GetString($bytes, 0, $length) : ''
                    if ("$arg $decoded" -like '*PRIVATE KEY*') { $call.Program }
                }
            }
            $exposed | Should -BeNullOrEmpty
        }
    }

    Context 'the GitHub token (S2)' {
        It 'is limited to this repo and to named permissions' {
            Start-ClaudeBox zz-test-repo
            $request = $global:ClaudeBoxRequests | Where-Object { $_.Method -eq 'Post' -and $_.Uri -like '*/app/installations/*/access_tokens' }
            $request | Should -Not -BeNullOrEmpty -Because 'the token should be requested from GitHub with a scope'
            Assert-AppIdentifier 'Installation ID' 456 ($request.Uri -replace '^.*/app/installations/([^/]*)/access_tokens$', '$1')
            $body = $request.Body | ConvertFrom-Json
            @($body.repositories) | Should -Be @('zz-test-repo')
            @($body.permissions.PSObject.Properties) | Should -Not -BeNullOrEmpty
        }

        It 'is requested with a JWT signed by the app key' {
            Start-ClaudeBox zz-test-repo
            $request = $global:ClaudeBoxRequests | Where-Object Method -eq 'Post'
            $request | Should -Not -BeNullOrEmpty
            $head, $payload, $signature = ($request.Headers.Authorization -replace '^Bearer ').Split('.')
            # JWT parts are base64url without padding
            $global:ClaudeBoxRsa.VerifyData([Text.Encoding]::UTF8.GetBytes("$head.$payload"),
                [Buffers.Text.Base64Url]::DecodeFromChars($signature),
                'SHA256', [Security.Cryptography.RSASignaturePadding]::Pkcs1) | Should -BeTrue
            $iss = ([Text.Encoding]::UTF8.GetString([Buffers.Text.Base64Url]::DecodeFromChars($payload)) | ConvertFrom-Json).iss
            Assert-AppIdentifier 'App ID' 123 $iss
        }
    }

    Context 'failures (S3)' {
        It 'starts nothing and leaves no token behind when the Claude token cannot be read' {
            $global:ClaudeBoxFailClaudeToken = $true
            try { Start-ClaudeBox zz-test-repo } catch { }
            Get-Call wsl | Should -BeNullOrEmpty
            $env:GH_TOKEN | Should -BeNullOrEmpty
            $env:CLAUDE_CODE_OAUTH_TOKEN | Should -BeNullOrEmpty
            if ($global:ClaudeBoxIssued) { Test-Revoked | Should -BeTrue }
        }

        It 'cleans up when wsl fails' {
            $global:ClaudeBoxFailWsl = $true
            { Start-ClaudeBox zz-test-repo } | Should -Throw '*wsl broke*'
            $env:GH_TOKEN | Should -BeNullOrEmpty
            $env:CLAUDE_CODE_OAUTH_TOKEN | Should -BeNullOrEmpty
            Test-Revoked | Should -BeTrue
        }

        # A native program's exit code doesn't trip $ErrorActionPreference = 'Stop', so a failed
        # clone has to be checked for, or claude starts in a folder that doesn't exist
        It 'stops before starting claude when the clone fails, and cleans up' {
            $global:ClaudeBoxFailClone = $true
            { Start-ClaudeBox zz-test-repo } | Should -Throw
            Get-Call wsl | Where-Object { $_.Args -contains 'claude' } | Should -BeNullOrEmpty
            Test-Path Env:GH_TOKEN | Should -BeFalse
            Test-Path Env:CLAUDE_CODE_OAUTH_TOKEN | Should -BeFalse
            $env:WSLENV | Should -Be 'EXISTING/p'
            Test-Revoked | Should -BeTrue
        }

        # The token expires within an hour anyway, so a failed revoke is worth a warning, not an error
        It 'warns, without an error, when the token cannot be revoked' {
            $global:ClaudeBoxFailRevoke = $true
            $output = Start-ClaudeBox zz-test-repo 2>&1 3>&1
            @($output | Where-Object { $_ -is [Management.Automation.ErrorRecord] }) | Should -BeNullOrEmpty
            $warnings = @($output | Where-Object { $_ -is [Management.Automation.WarningRecord] })
            $warnings | Should -Not -BeNullOrEmpty
            "$warnings" | Should -Not -BeLike '*ghs_test*'
            Test-Path Env:GH_TOKEN | Should -BeFalse
            Test-Path Env:CLAUDE_CODE_OAUTH_TOKEN | Should -BeFalse
            $env:WSLENV | Should -Be 'EXISTING/p'
        }
    }

    Context 'the repo name (S4)' {
        It "rejects '<_>' before running anything" -ForEach '.', '..', 'a b', 'x;rm', '$(id)' {
            { Start-ClaudeBox $_ } | Should -Throw
            $global:ClaudeBoxCalls | Should -BeNullOrEmpty
            $global:ClaudeBoxRequests | Should -BeNullOrEmpty
        }

        # Typed, so an option where the repo should be is read the way you'd type it
        It "rejects '<_>', with no repo first, before running anything" -ForEach '', '-p hi', '--resume', '-- -c' {
            { & ([scriptblock]::Create("Start-ClaudeBox $_")) } | Should -Throw '*usage: Start-ClaudeBox*'
            $global:ClaudeBoxCalls | Should -BeNullOrEmpty
            $global:ClaudeBoxRequests | Should -BeNullOrEmpty
        }

        # A .NET regex ending in $ lets this through: $ also matches before a final newline
        It 'rejects a name with a trailing newline' {
            { Start-ClaudeBox "zz`n" } | Should -Throw
            $global:ClaudeBoxCalls | Should -BeNullOrEmpty
            $global:ClaudeBoxRequests | Should -BeNullOrEmpty
        }

        # ValidatePattern ignores case by default, and case-insensitive [A-Za-z] in .NET also
        # matches these, because they lowercase to ASCII k and i
        It 'rejects the non-ASCII letter <Name>' -ForEach @(
            @{ Name = 'U+212A KELVIN SIGN'; Value = "$([char]0x212A)" }
            @{ Name = 'U+0130 CAPITAL I WITH DOT ABOVE'; Value = "a$([char]0x0130)" }
        ) {
            { Start-ClaudeBox $Value } | Should -Throw
            $global:ClaudeBoxCalls | Should -BeNullOrEmpty
            $global:ClaudeBoxRequests | Should -BeNullOrEmpty
        }

        It 'is not part of the sh command text' {
            Start-ClaudeBox zz-test-repo
            $scripts = foreach ($call in Get-Call wsl) {
                $i = [Array]::IndexOf($call.Args, '-c')
                if ($i -ge 0) { $call.Args[$i + 1] }
            }
            $scripts | Should -Not -BeNullOrEmpty
            $scripts | Should -Not -BeLike '*zz-test-repo*'
        }
    }

    Context 'WSLENV (S5)' {
        # Only the two tokens go into the box, not whatever Windows already lists
        It 'shares only the tokens with the box, dropping existing entries' {
            Start-ClaudeBox zz-test-repo
            foreach ($call in Get-Call wsl) {
                $call.WSLENV -split ':' | Sort-Object | Should -Be 'CLAUDE_CODE_OAUTH_TOKEN/u', 'GH_TOKEN/u'
            }
        }

        It 'is put back afterwards' {
            Start-ClaudeBox zz-test-repo
            $env:WSLENV | Should -Be 'EXISTING/p'
        }

        It 'stays unset if it was unset' {
            Remove-Item Env:WSLENV
            Start-ClaudeBox zz-test-repo
            Test-Path Env:WSLENV | Should -BeFalse
        }
    }

    Context '1Password (S7)' {
        It 'reads secrets only through the op that Get-TrustedOp returns' {
            Start-ClaudeBox zz-test-repo
            Get-Call path-op | Should -BeNullOrEmpty
            Get-Call op | Should -Not -BeNullOrEmpty
        }

        # A PowerShell operator inside a native call, as in (& $op document get ... -join "`n"),
        # is passed to op as arguments. The fake ignores them, but the real op rejects unknown options.
        It 'gives op no single-dash options or newlines' {
            Start-ClaudeBox zz-test-repo
            $bad = foreach ($call in Get-Call op) {
                $call.Args | Where-Object { $_ -match '^-[^-]' -or $_.Contains("`n") }
            }
            $bad | Should -BeNullOrEmpty
        }

        It 'does nothing when op is not trusted' {
            Mock -ModuleName Emily.PowerShell.Claude Get-TrustedOp { throw 'untrusted op' }
            { Start-ClaudeBox zz-test-repo } | Should -Throw '*untrusted op*'
            $global:ClaudeBoxCalls | Should -BeNullOrEmpty
            $env:WSLENV | Should -Be 'EXISTING/p'
        }
    }
}
