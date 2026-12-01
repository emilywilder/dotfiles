# Checks every Emily.PowerShell.* module's manifest against its .psm1

BeforeDiscovery {
    Import-Module (Join-Path $PSScriptRoot .. TestHelpers.psm1) -Force
    $modules = Get-ChildItem (Get-RepoModulePath) -Directory -Filter 'Emily.PowerShell.*' | ForEach-Object {
        @{ Name = $_.Name; Manifest = Join-Path $_.FullName "$($_.Name).psd1"; Script = Join-Path $_.FullName "$($_.Name).psm1" }
    }
}

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot .. TestHelpers.psm1) -Force
    $savedModulePath = Use-RepoModulePath

    # Names of every function defined anywhere in a script, including inside if/else blocks
    function Get-DefinedFunction([string]$Path) {
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$null)
        $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true).Name
    }
}

AfterAll {
    $env:PSModulePath = $savedModulePath
}

Describe '<Name> manifest' -Tag Unit -ForEach $modules {
    BeforeAll {
        $data = Import-PowerShellDataFile $Manifest
    }

    It 'passes Test-ModuleManifest' {
        { Test-ModuleManifest $Manifest -ErrorAction Stop } | Should -Not -Throw
    }

    It 'lists functions by name, so they autoload (no wildcards)' {
        $data.FunctionsToExport | Should -Not -BeNullOrEmpty
        $data.FunctionsToExport | Where-Object { $_ -match '[*?]' } | Should -BeNullOrEmpty
    }

    It 'defines every function in FunctionsToExport' {
        $defined = Get-DefinedFunction $Script
        $data.FunctionsToExport | Where-Object { $_ -notin $defined } | Should -BeNullOrEmpty
    }

    It 'requires only modules that are in the repo' {
        foreach ($required in @($data.RequiredModules)) {
            if ($required) { Join-Path (Get-RepoModulePath) $required | Should -Exist }
        }
    }
}

Describe 'Emily.PowerShell.Common load rules' -Tag Unit {
    # The header in Emily.PowerShell.Common.psm1: profile.ps1 imports it in every shell,
    # so it may contain only function definitions and Export-ModuleMember, and no RequiredModules
    BeforeAll {
        $dir = Join-Path (Get-RepoModulePath) Emily.PowerShell.Common
        $ast = [System.Management.Automation.Language.Parser]::ParseFile(
            (Join-Path $dir Emily.PowerShell.Common.psm1), [ref]$null, [ref]$null)
    }

    It 'has no top-level code besides functions and Export-ModuleMember' {
        $other = $ast.EndBlock.Statements | Where-Object {
            -not ($_ -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and
            -not ($_.Extent.Text -match '^Export-ModuleMember\b')
        }
        $other.Extent.Text | Should -BeNullOrEmpty
    }

    It 'has no RequiredModules' {
        (Import-PowerShellDataFile (Join-Path $dir Emily.PowerShell.Common.psd1)).RequiredModules | Should -BeNullOrEmpty
    }
}
