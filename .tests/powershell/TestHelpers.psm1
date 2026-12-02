# Helpers for the PowerShell tests
# Everything here points at the repo's files, never at the deployed copies in ~/.config or ~/.local

# Root of the dotfiles repo (this file is at .tests/powershell/TestHelpers.psm1)
function Get-RepoRoot {
    (Resolve-Path (Join-Path $PSScriptRoot .. ..)).Path
}

# The repo's module folder (what staux links into ~/.local/share/powershell/Modules)
function Get-RepoModulePath {
    Join-Path (Get-RepoRoot) powershell .local share powershell Modules
}

# The repo's profile entry point (what winfiles points $PROFILE.CurrentUserAllHosts at)
function Get-RepoProfilePath {
    Join-Path (Get-RepoRoot) powershell .config powershell profile.ps1
}

# Puts the repo's modules first on PSModulePath, so RequiredModules resolve to them
# and not to deployed copies. Returns the previous value, to put back afterwards.
function Use-RepoModulePath {
    $previous = $env:PSModulePath
    $env:PSModulePath = (Get-RepoModulePath) + [IO.Path]::PathSeparator + $env:PSModulePath
    $previous
}

# Copies the repo's profile folder (profile.ps1 and profile.d) to $Destination, so a test
# can change a file in it, e.g. logout.ps1. Returns the copy's profile.ps1.
function Copy-RepoProfile([Parameter(Mandatory)][string]$Destination) {
    $null = New-Item -ItemType Directory -Force -Path $Destination
    Copy-Item -Path (Join-Path (Split-Path (Get-RepoProfilePath)) *) -Destination $Destination -Recurse -Force
    Join-Path $Destination profile.ps1
}

# Snapshot of every environment variable, for Restore-Environment
function Save-Environment {
    $saved = @{}
    foreach ($var in Get-ChildItem Env:) { $saved[$var.Name] = $var.Value }
    $saved
}

# Puts the environment back to a Save-Environment snapshot: removes variables added
# since, and resets the ones that changed or were removed
function Restore-Environment([Parameter(Mandatory)][hashtable]$Saved) {
    foreach ($var in Get-ChildItem Env:) {
        if (-not $Saved.ContainsKey($var.Name)) { Remove-Item -LiteralPath "Env:$($var.Name)" }
    }
    foreach ($name in $Saved.Keys) {
        if ([Environment]::GetEnvironmentVariable($name) -cne $Saved[$name]) {
            [Environment]::SetEnvironmentVariable($name, $Saved[$name])
        }
    }
}

# Creates a fake program in $Directory that Get-Command -CommandType Application finds.
# With -Echo it prints its arguments space-separated; otherwise it does nothing.
# [AI:Claude]
function New-StubCommand {
    param(
        [Parameter(Mandatory)][string]$Directory,
        [Parameter(Mandatory)][string]$Name,
        [switch]$Echo
    )
    $null = New-Item -ItemType Directory -Force -Path $Directory
    if ($IsWindows) {
        $path = Join-Path $Directory "$Name.cmd"
        Set-Content -LiteralPath $path -Value ('@echo off', ($Echo ? 'echo %*' : 'exit /b 0'))
    } else {
        $path = Join-Path $Directory $Name
        Set-Content -LiteralPath $path -Value ('#!/bin/sh', ($Echo ? 'echo "$@"' : 'exit 0'))
        chmod +x $path
    }
    $path
}

# Loads the repo's profile in a separate pwsh with a throwaway home folder and returns
# a summary of the resulting session. Loading the profile changes PATH, PSReadLine and
# global variables, so it never runs in the test session itself.
# [AI:Claude]
function Invoke-ProfileInChild {
    param(
        # Folder to use as $HOME (and USERPROFILE), e.g. a TestDrive: path
        [Parameter(Mandatory)][string]$HomePath,
        # Load PSReadLine first, as the console host does when it will show a prompt
        [switch]$Interactive,
        # Extra environment variables for the child, as if inherited from a parent shell
        [hashtable]$Environment = @{},
        # Profile to load, e.g. from Copy-RepoProfile; defaults to the repo's
        [string]$ProfilePath = (Get-RepoProfilePath),
        # Script to run in the child after the profile has loaded and been checked,
        # as if typed during the session
        [string]$AfterLoad
    )
    $null = New-Item -ItemType Directory -Force -Path $HomePath
    $result = Join-Path $HomePath 'profile-result.json'
    $script = Join-Path $HomePath 'load-profile.ps1'
    $afterLoadPath = Join-Path $HomePath 'after-load.ps1'
    Set-Content -LiteralPath $afterLoadPath -Value $AfterLoad

    # Runs in the child. Writes JSON to a file, because the tools' init scripts may print to stdout.
    Set-Content -LiteralPath $script -Value @'
param([string]$ProfilePath, [string]$ModulePath, [string]$ResultPath, [string]$AfterLoadPath, [switch]$Interactive)
$env:PSModulePath = $ModulePath + [IO.Path]::PathSeparator + $env:PSModulePath
if ($Interactive) { Import-Module PSReadLine }

$before = (Get-Variable).Name
$Error.Clear()
$output = @(. $ProfilePath)
$newVariables = @((Get-Variable).Name | Where-Object { $_ -notin $before -and $_ -notin 'before', 'output' })
$errors = @($Error | ForEach-Object { "$_" })

function Get-KeyFunction([string]$Key) {
    if (-not (Get-Module PSReadLine)) { return $null }
    (Get-PSReadLineKeyHandler -Bound | Where-Object Key -eq $Key | Select-Object -First 1).Function
}
function Get-CommandType([string]$Name) {
    $cmd = Get-Command $Name -ErrorAction Ignore | Select-Object -First 1
    if ($cmd) { "$($cmd.CommandType)" }
}

$summary = [ordered]@{
    OutputCount      = $output.Count
    Errors           = $errors
    NewVariables     = $newVariables
    Interactive      = [bool](Get-Command Test-InteractiveShell -ErrorAction Ignore) -and (Test-InteractiveShell)
    TestCommandFrom  = (Get-Command Test-Command -ErrorAction Ignore).Source
    Modules          = @(Get-Module | ForEach-Object Name)
    Path             = @($env:PATH -split [IO.Path]::PathSeparator)
    Env              = [ordered]@{
        XDG_DATA_HOME   = $env:XDG_DATA_HOME
        XDG_CONFIG_HOME = $env:XDG_CONFIG_HOME
        XDG_STATE_HOME  = $env:XDG_STATE_HOME
        XDG_CACHE_HOME  = $env:XDG_CACHE_HOME
        SHELL           = $env:SHELL
        __MISE_ORIG_PATH = $env:__MISE_ORIG_PATH
    }
    Keys             = [ordered]@{ Tab = Get-KeyFunction Tab; CtrlR = Get-KeyFunction Ctrl+r; CtrlT = Get-KeyFunction Ctrl+t }
    LogoutRegistered = [bool](Get-EventSubscriber -SourceIdentifier PowerShell.Exiting -ErrorAction Ignore)
    Ls               = [ordered]@{ AfterLoad = Get-CommandType ls }
}

# Re-import the aliases module (N2): ls has to become a function again
if (Get-Module Emily.PowerShell.Aliases) {
    Remove-Module Emily.PowerShell.Aliases
    $summary.Ls.AfterRemove = Get-CommandType ls
    Import-Module Emily.PowerShell.Aliases
    $summary.Ls.AfterReimport = Get-CommandType ls
}

$summary | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $ResultPath

. $AfterLoadPath
'@

    $saved = @{}
    foreach ($name in @('HOME', 'USERPROFILE', 'LOCALAPPDATA', 'APPDATA', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_STATE_HOME', 'XDG_CACHE_HOME') + @($Environment.Keys)) {
        $saved[$name] = [Environment]::GetEnvironmentVariable($name)
    }
    try {
        # The child's $HOME comes from these. Clear XDG_* so env.ps1 is what sets them.
        $env:HOME = $HomePath
        $env:USERPROFILE = $HomePath
        if ($IsWindows) {
            $env:LOCALAPPDATA = Join-Path $HomePath AppData Local
            $env:APPDATA = Join-Path $HomePath AppData Roaming
        }
        foreach ($name in 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_STATE_HOME', 'XDG_CACHE_HOME') {
            [Environment]::SetEnvironmentVariable($name, $null)
        }
        foreach ($name in $Environment.Keys) {
            [Environment]::SetEnvironmentVariable($name, $Environment[$name])
        }
        # -File passes every argument as a string, so a switch is the only way to send a boolean
        $argv = @('-NoProfile', '-NonInteractive', '-File', $script,
            '-ProfilePath', $ProfilePath, '-ModulePath', (Get-RepoModulePath), '-ResultPath', $result,
            '-AfterLoadPath', $afterLoadPath)
        if ($Interactive) { $argv += '-Interactive' }
        $console = & ([Environment]::ProcessPath) @argv 2>&1
    } finally {
        foreach ($name in $saved.Keys) { [Environment]::SetEnvironmentVariable($name, $saved[$name]) }
    }

    if (-not (Test-Path -LiteralPath $result)) {
        throw "profile child process wrote no result (exit $LASTEXITCODE):`n$($console -join "`n")"
    }
    $summary = Get-Content -LiteralPath $result -Raw | ConvertFrom-Json
    $summary | Add-Member -NotePropertyName Console -NotePropertyValue @($console | ForEach-Object { "$_" })
    $summary
}

Export-ModuleMember -Function Get-RepoRoot, Get-RepoModulePath, Get-RepoProfilePath, Use-RepoModulePath,
    Copy-RepoProfile, Save-Environment, Restore-Environment, New-StubCommand, Invoke-ProfileInChild
