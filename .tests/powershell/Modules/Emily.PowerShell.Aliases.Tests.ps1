BeforeAll {
    Import-Module (Join-Path $PSScriptRoot .. TestHelpers.psm1) -Force
    $savedModulePath = Use-RepoModulePath
    $savedPath = $env:PATH
    $modulePath = Join-Path (Get-RepoModulePath) Emily.PowerShell.Aliases

    # Stub programs, so the tests don't depend on what's installed
    $withEza = Join-Path $TestDrive with-eza
    $null = New-StubCommand -Directory $withEza -Name eza -Echo
    $null = New-StubCommand -Directory $withEza -Name diff -Echo
    $null = New-StubCommand -Directory $withEza -Name nvim
    $withoutEza = Join-Path $TestDrive without-eza
    $null = New-StubCommand -Directory $withoutEza -Name vim

    # Importing removes the built-in ls and diff aliases (Windows only); put them back afterwards
    $builtinAliases = @(Get-Alias ls, diff -ErrorAction Ignore | Select-Object Name, Definition)

    function Get-CommandType([string]$Name) {
        "$((Get-Command $Name -ErrorAction Ignore | Select-Object -First 1).CommandType)"
    }
}

AfterAll {
    Remove-Module Emily.PowerShell.Aliases -ErrorAction Ignore
    foreach ($alias in $builtinAliases) { Set-Alias -Name $alias.Name -Value $alias.Definition -Scope Global }
    $env:PATH = $savedPath
    $env:PSModulePath = $savedModulePath
}

Describe 'Emily.PowerShell.Aliases with eza and diff installed' -Tag Unit {
    BeforeAll {
        $env:PATH = $withEza + [IO.Path]::PathSeparator + $savedPath
        Import-Module $modulePath -Force
    }

    It 'replaces <_> with a function' -ForEach 'ls', 'diff' {
        Get-CommandType $_ | Should -Be 'Function'
    }

    It 'defines the eza shortcuts' -ForEach 'l', 'lsd', 'lss', 'lst' {
        Get-CommandType $_ | Should -Be 'Function'
    }

    It 'runs eza with icons for ls' {
        ls -a | Should -Be '--icons=auto -a'
    }

    It 'runs the diff program with unified, colored output' {
        diff a b | Should -Be '-u --color a b'
    }

    It 'points vi at nvim' {
        (Get-Alias vi).Definition | Should -Be 'nvim'
    }

    It 'points claude-box at Start-ClaudeBox' {
        (Get-Alias claude-box).Definition | Should -Be 'Start-ClaudeBox'
    }

    It 'makes ls a function again after Remove-Module and Import-Module (N2)' {
        Remove-Module Emily.PowerShell.Aliases
        Get-CommandType ls | Should -Not -Be 'Function'
        Import-Module $modulePath
        Get-CommandType ls | Should -Be 'Function'
    }
}

Describe 'Emily.PowerShell.Aliases without eza' -Tag Unit {
    BeforeAll {
        Remove-Module Emily.PowerShell.Aliases -ErrorAction Ignore
        # Only the stub folder: no eza, no nvim, no diff program
        $env:PATH = $withoutEza
        Import-Module $modulePath -Force
    }

    AfterAll {
        $env:PATH = $savedPath
    }

    It 'makes l an alias for Get-ChildItem' {
        (Get-Alias l).Definition | Should -Be 'Get-ChildItem'
    }

    It 'defines the Get-ChildItem fallbacks' -ForEach 'lsd', 'lss', 'lst' {
        Get-CommandType $_ | Should -Be 'Function'
    }

    It 'does not export ls or diff functions' {
        Get-Command ls, diff -CommandType Function -ErrorAction Ignore | Should -BeNullOrEmpty
    }

    It 'falls back to vim for vi' {
        (Get-Alias vi).Definition | Should -Be 'vim'
    }
}
