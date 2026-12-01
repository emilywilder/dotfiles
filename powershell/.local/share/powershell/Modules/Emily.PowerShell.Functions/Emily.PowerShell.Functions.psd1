@{
    RootModule        = 'Emily.PowerShell.Functions.psm1'
    ModuleVersion     = '0.0.1'
    GUID              = '7b76d85f-6bf1-4237-a647-0464d76f24a6'
    Author            = 'emily'
    Description       = "Emily's custom functions"
    PowerShellVersion = '7.0'

    FunctionsToExport = @(
        'paths', 'Format-Size', 'dus'
    )
    AliasesToExport   = @()
    CmdletsToExport   = @()
    VariablesToExport = @()
}
