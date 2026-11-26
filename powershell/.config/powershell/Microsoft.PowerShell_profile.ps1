# Tests whether this shell will show an interactive prompt (zsh: [[ -o interactive ]])
# The console host only loads PSReadLine when it is going to show a prompt,
# so this is false for `pwsh -Command` and `pwsh -File` but true for `pwsh -NoExit -Command`
# [AI:Claude]
function Test-InteractiveShell() { [bool](Get-Module PSReadLine) }

function Set-Paths() {
    # Paths
    $env:Path = (Join-Path $HOME .local share powershell Scripts) + ';' + $env:Path
    $env:Path = (Join-Path $HOME bin) + ';' + $env:Path
    $env:Path = (Join-Path $HOME .local bin) + ';' + $env:Path
}

function Set-Readline() {
    ## Start with emacs readline (this includes ^D exit)
    Set-PSReadLineOption -EditMode Emacs

    ## Use arrow keys to move between words
    Set-PSReadlineKeyHandler -Key Ctrl+LeftArrow -Function BackwardWord
    Set-PSReadlineKeyHandler -Key Ctrl+RightArrow -Function ForwardWord
    Set-PSReadlineKeyHandler -Key Ctrl+a -Function BeginningOfLine
    Set-PSReadlineKeyHandler -Key Ctrl+e -Function EndOfLine

    ## Set tab completion to emulate ZSH
    ## Source: https://gist.github.com/MeganaD/fe3894b39697da767b8b19b3e0bc047b
    Set-PSReadlineKeyHandler -Key Tab -Function MenuComplete

    ## Put cursor at end of line for history selection
    Set-PSReadLineOption -HistorySearchCursorMovesToEnd
}

function Set-Hooks() {
    # OMP
    $config = "~/.config/omp/catppuccin_frappe.omp.json"
    oh-my-posh init pwsh --config "$config" | Invoke-Expression

    mise activate pwsh | Out-String | Invoke-Expression
}

if ( Test-InteractiveShell ) {
    # env
    $env:SHELL = "pwsh"
    $env:CLAUDE_CODE_USE_POWERSHELL_TOOL = 1

    Set-Paths
    Set-Readline
    Set-Hooks

    # My custom command aliases and functions
    Import-Module Emily.Commands

    Set-Alias -Name find -Value "C:\Users\emily\scoop\shims\find.exe"
}

function gh {
    $real = Get-Command gh -CommandType Application -ErrorAction Stop | Select-Object -First 1
    if (-not $real) {
        throw "GitHub CLI ('gh') was not found"
    }

    try {
        $env:GH_TOKEN = op read "op://Private/znosqbt4fni7nbfg7u2fkoppfu/token"
        if (-not $env:GH_TOKEN) {
            throw "Failed to read the GitHub token from 1Password"
        }

        & $real.Source @args
        if (-not $?) {
            throw "gh exited unsuccessfully"
        }
    }
    catch {
        Write-Error $_
    }
    finally {
        Remove-Item Env:GH_TOKEN -ErrorAction SilentlyContinue
    }
}

function claude-box {
    param(
        [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9._-]+$')][string]$Repo,
        [Parameter(ValueFromRemainingArguments)]$Rest
    )
    $ghExe = Get-Command gh -CommandType Application | Select-Object -First 1
    $pem = op document get "GitHub App - Claude" --vault Private | Out-String
    $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($pem))
    $appID = op read "op://Private/GitHub App - Claude/App ID"
    $insID = op read "op://Private/GitHub App - Claude/Installation ID"
    $tok = (& $ghExe token generate --base64-key $b64 `
                --app-id $appID --installation-id $insID | ConvertFrom-Json).token
    Remove-Variable pem, b64, appID, insID

    $env:GH_TOKEN = $tok
    $env:CLAUDE_CODE_OAUTH_TOKEN = op read "op://AI Agents/Claude Code - claude-box/token"
    $env:WSLENV = "GH_TOKEN/u:CLAUDE_CODE_OAUTH_TOKEN/u"
    $dir = "/home/claude/code/$Repo"
    try {
        wsl -d claude-box -- sh -c "test -d $dir || gh repo clone emilywilder/$Repo $dir"
        wsl -d claude-box --cd $dir -- claude @Rest
    } finally {
        Remove-Item Env:GH_TOKEN, Env:CLAUDE_CODE_OAUTH_TOKEN, Env:WSLENV -ErrorAction SilentlyContinue
        & $ghExe token revoke --token $tok | Out-Null
    }
}
