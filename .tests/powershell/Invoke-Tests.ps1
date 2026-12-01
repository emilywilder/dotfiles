#Requires -Version 7.2
<#
.SYNOPSIS
    Runs the Pester tests for the PowerShell profile and modules in this repo.
.DESCRIPTION
    Tests live in .tests/ (a dot-folder) so neither stow nor staux links them into $HOME.
    They always test the repo's files, never the deployed copies.

    The tests run in a fresh `pwsh -NoProfile`, so your own profile and loaded modules
    can't affect them and the tests can't change your session.

    Tags:
      Unit     module tests, in-process, external programs replaced by stubs
      Profile  loads the repo profile in a separate pwsh with a throwaway home folder

    Needs Pester 6: Install-PSResource Pester -Scope CurrentUser
.EXAMPLE
    ./.tests/powershell/Invoke-Tests.ps1
.EXAMPLE
    ./.tests/powershell/Invoke-Tests.ps1 -Tag Unit -Output Normal
#>
[CmdletBinding()]
param(
    [string[]]$Tag = @('Unit', 'Profile'),
    [string[]]$ExcludeTag = @(),
    [ValidateSet('None', 'Normal', 'Detailed', 'Diagnostic')]
    [string]$Output = 'Detailed'
)

# Re-run in a clean process unless this already is one
if (-not $env:DOTFILES_TESTS_ISOLATED) {
    $env:DOTFILES_TESTS_ISOLATED = '1'
    try {
        # -File passes each argument as one string, so arrays go across comma-joined
        & ([Environment]::ProcessPath) -NoProfile -File $PSCommandPath `
            -Tag ($Tag -join ',') -ExcludeTag ($ExcludeTag -join ',') -Output $Output
    } finally {
        Remove-Item Env:DOTFILES_TESTS_ISOLATED
    }
    exit $LASTEXITCODE
}

$Tag = $Tag -split ',' | Where-Object { $_ }
$ExcludeTag = $ExcludeTag -split ',' | Where-Object { $_ }

# Windows PowerShell ships Pester 3, which uses different syntax
Import-Module Pester -MinimumVersion 6.0 -ErrorAction Stop

$config = New-PesterConfiguration
$config.Run.Path = $PSScriptRoot
$config.Run.Exit = $true
$config.Filter.Tag = $Tag
if ($ExcludeTag) { $config.Filter.ExcludeTag = $ExcludeTag }
$config.Output.Verbosity = $Output
Invoke-Pester -Configuration $config
