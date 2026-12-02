# Unit tests for the profile.d/rc.d scripts. Each one is dot-sourced here, as rc.ps1 does,
# with the programs it calls replaced by mocked functions (a function wins over a program
# of the same name), so they run the same way on every platform.

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot TestHelpers.psm1) -Force
    $savedModulePath = Use-RepoModulePath
    # rc.d scripts call Test-Command, and Mock needs the command to exist
    Import-Module (Join-Path (Get-RepoModulePath) Emily.PowerShell.Common) -Force
    $rcd = Join-Path (Get-RepoRoot) powershell .config powershell profile.d rc.d

    # Dot-sources an rc.d script as rc.ps1 does and returns the names of the variables it left behind.
    # Ignores $Matches, which PowerShell sets on every -match (it's already global in a real shell).
    function Invoke-RcScript([string]$Name) {
        $before = @((Get-Variable).Name) + 'before', 'Matches'
        . (Join-Path $rcd $Name)
        (Get-Variable).Name | Where-Object { $_ -notin $before }
    }
}

AfterAll {
    $env:PSModulePath = $savedModulePath
    Remove-Module Emily.PowerShell.Common -ErrorAction Ignore
}

Describe 'rc.d/wsl.ps1 (N5)' -Tag Unit {
    BeforeAll {
        # Stand-ins for the WSL programs, for Mock to replace
        function cmd.exe { }
        function wslpath { param([switch]$u, [string]$Path) }
    }

    BeforeEach {
        $savedEnv = Save-Environment
        Mock cmd.exe {
            'OneDrive=C:\Users\me\OneDrive'
            'APPDATA=C:\Users\me\AppData\Roaming'
            'LOCALAPPDATA=C:\Users\me\App=Data'
            'ProgramData='
            'PATH=C:\Windows'
        }
        Mock wslpath { '/mnt/c/' + ($Path.Substring(3) -replace '\\', '/') }
    }

    AfterEach {
        Restore-Environment $savedEnv
    }

    It 'does nothing outside WSL' {
        Mock Test-Command { $Name -ne 'wslinfo' }
        $null = Invoke-RcScript wsl.ps1
        Should -Invoke cmd.exe -Times 0 -Exactly
    }

    It 'does nothing when WSL interop is off (no cmd.exe)' {
        Mock Test-Command { $Name -ne 'cmd.exe' }
        $null = Invoke-RcScript wsl.ps1
        Should -Invoke cmd.exe -Times 0 -Exactly
    }

    It 'converts the Windows folders it knows to WSL paths' {
        Mock Test-Command { $true }
        $null = Invoke-RcScript wsl.ps1
        $env:OneDrive | Should -Be '/mnt/c/Users/me/OneDrive'
        $env:APPDATA | Should -Be '/mnt/c/Users/me/AppData/Roaming'
    }

    It 'keeps an = inside a value' {
        Mock Test-Command { $true }
        $null = Invoke-RcScript wsl.ps1
        Should -Invoke wslpath -ParameterFilter { $Path -eq 'C:\Users\me\App=Data' } -Times 1 -Exactly
        $env:LOCALAPPDATA | Should -Be '/mnt/c/Users/me/App=Data'
    }

    It 'skips empty values and variables not on its list' {
        Mock Test-Command { $true }
        $null = Invoke-RcScript wsl.ps1
        Should -Invoke wslpath -Times 3 -Exactly
        Should -Invoke wslpath -ParameterFilter { $Path -in '', 'C:\Windows' } -Times 0 -Exactly
    }

    It 'sets both the (x86) and the W32 names, like wsl.zsh' {
        Mock Test-Command { $true }
        Mock cmd.exe {
            'ProgramFiles(x86)=C:\Program Files (x86)'
            'CommonProgramFiles(x86)=C:\Program Files (x86)\Common Files'
        }
        $null = Invoke-RcScript wsl.ps1
        foreach ($name in 'ProgramFiles(x86)', 'ProgramFilesW32') {
            [Environment]::GetEnvironmentVariable($name) | Should -Be '/mnt/c/Program Files (x86)'
        }
        foreach ($name in 'CommonProgramFiles(x86)', 'CommonProgramFilesW32') {
            [Environment]::GetEnvironmentVariable($name) | Should -Be '/mnt/c/Program Files (x86)/Common Files'
        }
    }

    It 'leaks no variables' {
        Mock Test-Command { $true }
        Invoke-RcScript wsl.ps1 | Should -BeNullOrEmpty
    }
}

# A mock can't read stdin, so this one runs real programs: stand-in scripts in a child pwsh
# that has input piped to it. Not on Windows, where a script can't stand in for cmd.exe.
# [AI:Claude]
Describe 'rc.d/wsl.ps1 and stdin (P2)' -Tag Unit -Skip:$IsWindows {
    BeforeAll {
        $bin = Join-Path $TestDrive stdin-bin
        $null = New-Item -ItemType Directory -Force -Path $bin
        $programs = @{
            'wslinfo' = 'exit 0'
            'wslpath' = 'echo /mnt/c/a'
            # like the real cmd.exe, reads whatever is on stdin
            'cmd.exe' = "cat >/dev/null`nprintf 'APPDATA=C:\\a\r\n'"
        }
        foreach ($name in $programs.Keys) {
            Set-Content -LiteralPath (Join-Path $bin $name) -Value "#!/bin/sh`n$($programs[$name])"
            chmod +x (Join-Path $bin $name)
        }

        $script = Join-Path $TestDrive stdin.ps1
        Set-Content -LiteralPath $script -Value @'
param($Common, $Script, $Bin)
$env:PATH = $Bin + [IO.Path]::PathSeparator + $env:PATH
Import-Module $Common
. $Script
"APPDATA=$env:APPDATA"
"stdin=$([Console]::In.ReadToEnd().Trim())"
'@
        $output = 'typed-ahead' | & ([Environment]::ProcessPath) -NoProfile -File $script `
            (Join-Path (Get-RepoModulePath) Emily.PowerShell.Common) (Join-Path $rcd wsl.ps1) $bin
    }

    It 'still sets the folders' {
        $output | Should -Contain 'APPDATA=/mnt/c/a'
    }

    It 'leaves stdin for the shell' {
        $output | Should -Contain 'stdin=typed-ahead'
    }
}

Describe 'rc.d/home-manager.ps1 (N7)' -Tag Unit -Skip:$IsWindows {
    BeforeAll {
        # Stand-in for sh, for Mock to replace
        function sh { }
    }

    BeforeEach {
        $savedEnv = Save-Environment
        # What `sh -c '. "$1" && env -0'` prints: NUL-separated, with a newline inside HM_MULTILINE
        Mock sh {
            "HM_PLAIN=1`0HM_EQUALS=a=b`0HM_MULTILINE=line 1"
            "line 2`0"
        }
    }

    AfterEach {
        Restore-Environment $savedEnv
    }

    It 'does nothing without hm-session-vars.sh' {
        Mock Test-Path { $false } -ParameterFilter { $Path -like '*/hm-session-vars.sh' }
        $null = Invoke-RcScript home-manager.ps1
        Should -Invoke sh -Times 0 -Exactly
        $env:HM_PLAIN | Should -BeNullOrEmpty
    }

    Context 'with hm-session-vars.sh' {
        BeforeEach {
            Mock Test-Path { $true } -ParameterFilter { $Path -like '*/hm-session-vars.sh' }
        }

        It 'sets the variables it defines' {
            $null = Invoke-RcScript home-manager.ps1
            $env:HM_PLAIN | Should -Be '1'
        }

        It 'keeps an = inside a value' {
            $null = Invoke-RcScript home-manager.ps1
            $env:HM_EQUALS | Should -Be 'a=b'
        }

        It 'keeps a newline inside a value' {
            $null = Invoke-RcScript home-manager.ps1
            $env:HM_MULTILINE | Should -Be "line 1`nline 2"
        }

        It 'leaks no variables' {
            Invoke-RcScript home-manager.ps1 | Should -BeNullOrEmpty
        }
    }
}

Describe 'rc.d/colors.ps1 (R8)' -Tag Unit {
    BeforeAll {
        # Stand-in for dircolors, for Mock to replace
        function dircolors { param([switch]$b, [string]$File) }
    }

    BeforeEach {
        $savedEnv = Save-Environment
        $env:XDG_CONFIG_HOME = Join-Path $TestDrive config
        Remove-Item Env:LS_COLORS -ErrorAction Ignore
        Mock dircolors {
            "LS_COLORS='di=01;34:ln=01;36';"
            'export LS_COLORS'
        }
    }

    AfterEach {
        Restore-Environment $savedEnv
        Remove-Item (Join-Path $TestDrive config) -Recurse -Force -ErrorAction Ignore
    }

    It 'sets LS_COLORS from dircolors' {
        Mock Test-Command { $Name -eq 'dircolors' }
        $null = Invoke-RcScript colors.ps1
        $env:LS_COLORS | Should -Be 'di=01;34:ln=01;36'
    }

    It 'reads the file the dircolors package deploys' {
        Mock Test-Command { $Name -eq 'dircolors' }
        $null = Invoke-RcScript colors.ps1
        Should -Invoke dircolors -Times 1 -Exactly -ParameterFilter {
            # Where the file is under XDG_CONFIG_HOME, which stow/staux links from dircolors/.config
            $relative = [IO.Path]::GetRelativePath($env:XDG_CONFIG_HOME, $File)
            Test-Path -LiteralPath (Join-Path (Get-RepoRoot) dircolors .config $relative) -PathType Leaf
        }
    }

    It 'leaves LS_COLORS unset without dircolors' {
        Mock Test-Command { $false }
        $null = Invoke-RcScript colors.ps1
        $env:LS_COLORS | Should -BeNullOrEmpty
    }

    It 'drops LS_COLORS when eza has a theme' {
        Mock Test-Command { $true }
        $null = New-Item -ItemType File -Force -Path (Join-Path $env:XDG_CONFIG_HOME eza theme.yml)
        $null = Invoke-RcScript colors.ps1
        $env:EZA_CONFIG_DIR | Should -Be (Join-Path $env:XDG_CONFIG_HOME eza)
        $env:LS_COLORS | Should -BeNullOrEmpty
    }

    It 'keeps LS_COLORS when eza has no theme' {
        Mock Test-Command { $true }
        $null = Invoke-RcScript colors.ps1
        $env:LS_COLORS | Should -Be 'di=01;34:ln=01;36'
    }

    It 'leaks no variables' {
        Mock Test-Command { $true }
        Invoke-RcScript colors.ps1 | Should -BeNullOrEmpty
    }
}
