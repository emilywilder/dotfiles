@{
    RootModule        = 'Emily.PowerShell.Common.psm1'
    ModuleVersion     = '0.0.1'
    GUID              = 'caa9a71c-e4eb-4dda-9a5e-d5bdc6cf2ea0'
    Author            = 'emily'
    Description       = "Common functions for Emily.PowerShell modules"
    PowerShellVersion = '7.0'

    FunctionsToExport = @(
        'Test-InteractiveShell', 'Test-Command'
        'Get-TrustedOp'
        'Test-ProfileStubAltered'
    )
    AliasesToExport   = @()
    CmdletsToExport   = @()
    VariablesToExport = @()
}
