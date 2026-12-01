@{
    RootModule        = 'Emily.PowerShell.GitHub.psm1'
    ModuleVersion     = '0.0.1'
    GUID              = '33115fcc-445e-471f-85a3-38c6c8304b16'
    Author            = 'emily'
    Description       = "Emily's GitHub functions"
    PowerShellVersion = '7.0'

    FunctionsToExport = @('gh')
    AliasesToExport   = @()
    CmdletsToExport   = @()
    VariablesToExport = @()

    RequiredModules = @('Emily.PowerShell.Common')
}
