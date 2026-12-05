@{
    RootModule        = 'Emily.PowerShell.Claude.psm1'
    ModuleVersion     = '0.0.1'
    GUID              = '1e602e6d-c32a-4fcb-a46e-787c5aca7b13'
    Author            = 'emily'
    Description       = "Emily's Claude functions"
    PowerShellVersion = '7.5'

    FunctionsToExport = @('Start-ClaudeBox')
    AliasesToExport   = @()
    CmdletsToExport   = @()
    VariablesToExport = @()

    RequiredModules = @('Emily.PowerShell.Common')
}
