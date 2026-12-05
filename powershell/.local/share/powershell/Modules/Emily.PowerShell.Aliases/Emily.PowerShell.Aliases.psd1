@{
    RootModule        = 'Emily.PowerShell.Aliases.psm1'
    ModuleVersion     = '0.0.1'
    GUID              = '46db19bc-2409-499c-9e3f-7290bc9d8dea'
    Author            = 'emily'
    Description       = "Emily's custom command aliases"
    PowerShellVersion = '7.0'

    FunctionsToExport = @(
        'ls', 'l', 'lsd', 'lss', 'lst'
        'diff'
    )
    AliasesToExport   = @('l', 'find', 'vi', 'claude-box')
    CmdletsToExport   = @()
    VariablesToExport = @()

    RequiredModules = @('Emily.PowerShell.Common')
}
