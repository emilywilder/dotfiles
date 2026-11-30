if (Test-Command -Name wslpath) {
    # c:
    $env:SystemDrive = Join-Path / mnt c

    # ProgramData
    $env:ProgramData = Join-Path $env:SystemDrive ProgramData
    $env:ALLUSERSPROFILE = $env:ProgramData

    # user profile paths
    $env:USERPROFILE = Join-Path $env:SystemDrive Users $env:USERNAME
    $env:APPDATA = Join-Path $env:USERPROFILE AppData Roaming
    $env:LOCALAPPDATA = Join-Path $env:USERPROFILE AppData Local
    $env:OneDrive = Join-Path $env:USERPROFILE OneDrive

    # Program Files
    $env:ProgramFiles = Join-Path $env:SystemDrive "Program Files"
    $env:ProgramW6432 = $env:ProgramFiles
    $env:CommonProgramFiles = Join-Path $env:ProgramFiles "Common Files"
    $env:CommonProgramW6432 = $env:CommonProgramFiles

    # Program Files (x86)
    ${env:ProgramFiles(x86)} = Join-Path $env:SystemDrive "Program Files (x86)"
    ${env:CommonProgramFiles(x86)} = Join-Path ${env:ProgramFiles(x86)} "Common Files"
}
