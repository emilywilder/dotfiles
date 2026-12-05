# Emily.PowerShell.Claude Module

# What Start-ClaudeBox works with. None of these are secrets: the App ID and Installation ID are no
# use without the app's private key, which stays in 1Password. Module-private: only functions
# are exported.
# [AI:Claude]
$script:BoxConfig = @{
    Owner          = 'emilywilder'                      # the GitHub account the repos are under
    AppId          = 5705097                            # the "Claude" GitHub App
    InstallationId = '180709134'                        # its installation on Owner
    Permissions    = @{ contents = 'write'; pull_requests = 'write' }
    AppKey         = @{ Document = 'GitHub App - Claude'; Vault = 'Private' }    # in 1Password
    ClaudeToken    = 'op://AI Agents/Claude Code - claude-box/token'
    Distro         = 'claude-box'                       # the WSL distro
    CodeDir        = '/home/claude/code'                # where clones go, inside the distro
}

# Signs the app's JWT in-process, so the private key never appears in another program's arguments,
# and asks for a token limited to the given repos and permissions.
# JWT parts are base64url without padding (RFC 7515); Base64Url needs .NET 9, i.e. PowerShell 7.5+.
# [AI:Claude]
function New-GitHubAppToken(
    [string]$Pem,
    [long]$AppId,
    [string]$InstallationId,
    [string[]]$Repositories,
    [hashtable]$Permissions
) {
    $utf8 = [Text.Encoding]::UTF8
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $head = [Buffers.Text.Base64Url]::EncodeToString($utf8.GetBytes(
        '{"alg":"RS256","typ":"JWT"}')
    )
    $body = [Buffers.Text.Base64Url]::EncodeToString($utf8.GetBytes(
        ( @{ iat = $now - 60; exp = $now + 540; iss = $AppId } | ConvertTo-Json -Compress )
    ))
    $rsa = [Security.Cryptography.RSA]::Create()
    try {
        $rsa.ImportFromPem($Pem)
        $sig = $rsa.SignData(
            $utf8.GetBytes("$head.$body"),
            'SHA256',
            [Security.Cryptography.RSASignaturePadding]::Pkcs1
        )
    } finally {
        $rsa.Dispose()
    }
    (Invoke-RestMethod -Method Post `
        -Uri "https://api.github.com/app/installations/$InstallationId/access_tokens" `
        -Headers @{
            Authorization = "Bearer $head.$body.$([Buffers.Text.Base64Url]::EncodeToString($sig))"
            Accept = 'application/vnd.github+json'
        } `
        -ContentType application/json `
        -Body (
            @{ repositories = $Repositories; permissions = $Permissions } | ConvertTo-Json -Compress
        )
    ).token
}

# Revokes an installation token made by New-GitHubAppToken. The token authorises its own revoke.
function Revoke-GitHubAppToken([string]$Token) {
    Invoke-RestMethod -Method Delete -Uri https://api.github.com/installation/token `
        -Headers @{ Authorization = "Bearer $Token" }
}

# Status lines for Start-ClaudeBox, prefixed with the box's name. Write-Host goes to the
# information stream, so 6>$null silences them, and $PSStyle honours NO_COLOR. Never pass a
# token or anything from op to this.
# [AI:Claude]
function Write-BoxStatus([string]$Message) {
    Write-Host "$($PSStyle.Foreground.BrightBlack)claude-box:$($PSStyle.Reset) $Message"
}

# Throws Start-ClaudeBox's usage error unless $Name is a safe repo name:
# - [A-Za-z0-9] first means it can't start with - (read as an option) or . (so not . or ..)
# - \z, not $: in .NET, $ also matches before a final newline
# - -cnotmatch is case-sensitive. Ignoring case, [A-Za-z] also matches K (U+212A) and
#   İ (U+0130)
function Assert-BoxRepoName([string]$Name) {
    if ($Name -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._-]*\z') {
        throw ("usage: Start-ClaudeBox <repo> [claude's options] ('$Name' isn't a repo name). " +
            'See Start-ClaudeBox --help')
    }
}

# The environment variables Start-ClaudeBox changes, saved so Restore-BoxEnvironment can put them
# back exactly, unset ones included.
function Save-BoxEnvironment {
    $saved = @{}
    foreach ($name in 'GH_TOKEN', 'CLAUDE_CODE_OAUTH_TOKEN', 'WSLENV') {
        $saved[$name] = [Environment]::GetEnvironmentVariable($name)
    }
    $saved
}

function Restore-BoxEnvironment([hashtable]$Saved) {
    foreach ($name in $Saved.Keys) {
        [Environment]::SetEnvironmentVariable($name, $Saved[$name] ?? [NullString]::Value)
    }
}

# Hands the tokens to the box. WSLENV passes variables from Windows to WSL directly, with no
# process in between, and lists only these two, so nothing else from Windows reaches the box.
function Set-BoxEnvironment([string]$GitHubToken, [string]$ClaudeToken) {
    $env:GH_TOKEN = $GitHubToken
    $env:CLAUDE_CODE_OAUTH_TOKEN = $ClaudeToken
    $env:WSLENV = 'GH_TOKEN/u:CLAUDE_CODE_OAUTH_TOKEN/u'
}

# A GitHub token for this one repo, signed with the app key from 1Password. $Op is the op
# that Get-TrustedOp returned.
function New-BoxGitHubToken($Op, [string]$Repo) {
    $cfg = $script:BoxConfig
    New-GitHubAppToken `
        -Pem ((& $Op document get $cfg.AppKey.Document --vault $cfg.AppKey.Vault) -join "`n") `
        -AppId $cfg.AppId `
        -InstallationId $cfg.InstallationId `
        -Repositories $Repo `
        -Permissions $cfg.Permissions
}

# The Claude Code OAuth token that claude uses inside the box
function Read-BoxClaudeToken($Op) {
    & $Op read $script:BoxConfig.ClaudeToken
}

# Clones $FullName (owner/repo) into $Dir in the box, unless it's already there.
# - --exec runs sh directly. With --, wsl joins the arguments into one line for the default
#   shell, which would expand $1 and $2 itself.
# - $Dir and $FullName go to sh as $1 and $2, so they're never read as shell code.
# - The script reports an existing clone; gh reports a new one itself.
# - A here-string takes the file's line endings, and sh fails on CRLF, so any `r is stripped.
function Initialize-BoxClone([string]$Dir, [string]$FullName) {
    $clone = @'
if test -d "$1"; then
    echo "claude-box: using the existing clone at $1"
else
    gh repo clone "$2" "$1"
fi
'@.Replace("`r", '')
    wsl -d $script:BoxConfig.Distro --exec sh -c $clone sh $Dir $FullName
    if ($LASTEXITCODE) {
        throw "couldn't clone $FullName (wsl exited with $LASTEXITCODE)"
    }
}

# Runs claude in $Dir. This stays on --, not --exec, in case claude needs the login shell;
# the cost is that the shell re-parses $Arguments, which are your own typed options.
function Invoke-BoxClaude([string]$Dir, [string[]]$Arguments) {
    wsl -d $script:BoxConfig.Distro --cd $Dir -- claude @Arguments
}

<#
.SYNOPSIS
    Starts Claude Code in the claude-box WSL distro, in a clone of emilywilder/<repo>.

.DESCRIPTION
    Start-ClaudeBox <repo> [claude's options]
    Start-ClaudeBox --help

    claude-box is an alias for Start-ClaudeBox (from Emily.PowerShell.Aliases).

    The first argument is the repository name: letters, digits, '.', '_' and '-', starting
    with a letter or digit. Everything after it is passed to claude unchanged, short options
    such as -p and -r included.

    Start-ClaudeBox:
    1. Creates a GitHub token for emilywilder/<repo> only, allowed to write contents and pull
       requests. It's signed with the GitHub App key from 1Password.
    2. Reads the Claude Code token from 1Password.
    3. Clones the repo into /home/claude/code/<repo>, unless it's already there.
    4. Starts claude in that directory. Only the two tokens reach the box.
    5. Afterwards, removes the tokens from the environment and revokes the GitHub token. If
       the revoke fails, it warns: the token expires within an hour anyway.

    Status lines go to the information stream; add 6>$null to hide them.

.EXAMPLE
    Start-ClaudeBox dotfiles

    Starts a new Claude session in emilywilder/dotfiles.

.EXAMPLE
    claude-box dotfiles --resume

    The same through the alias, picking a conversation to resume.

.EXAMPLE
    Start-ClaudeBox dotfiles -p "list the open TODOs"

    Asks one question, prints the answer and exits.

.EXAMPLE
    Start-ClaudeBox dotfiles -c 6>$null

    Continues the last conversation without the status lines.

.EXAMPLE
    Start-ClaudeBox --help

    Shows this help. After a repo name, --help goes to claude: Start-ClaudeBox dotfiles --help
    shows claude's own help.

.NOTES
    Needs PowerShell 7.5 or later, the 1Password CLI (found by Get-TrustedOp), and the
    claude-box WSL distro with gh, git and claude installed.
#>
function Start-ClaudeBox {
    # A simple function, so everything after the repo name reaches claude as typed. An advanced
    # function would take -d and -v as -Debug and -Verbose, and find -p, -r and -w ambiguous.
    # PowerShell drops a --, so Start-ClaudeBox <repo> -- -p still works.
    $ErrorActionPreference = 'Stop'

    # only in place of the repo name; after it, --help is claude's
    if ($args.Count -and $args[0] -ceq '--help') {
        Get-Help Start-ClaudeBox
        return
    }

    # checked before anything runs
    $Repo = "$($args[0])"
    Assert-BoxRepoName $Repo
    $Rest = @($args | Select-Object -Skip 1)

    $op = Get-TrustedOp
    $cfg = $script:BoxConfig
    $fullName = "$($cfg.Owner)/$Repo"
    $dir = "$($cfg.CodeDir)/$Repo"

    # The try starts before any secret exists, so finally always cleans up: the environment
    # goes back as it was and the GitHub token, once created, is revoked.
    $saved = Save-BoxEnvironment
    $ghToken = $null
    try {
        Write-BoxStatus "creating a GitHub token for $fullName (key from 1Password)"
        $ghToken = New-BoxGitHubToken $op $Repo
        Write-BoxStatus 'reading the Claude Code token from 1Password'
        $claudeToken = Read-BoxClaudeToken $op
        if (-not $ghToken -or -not $claudeToken) {
            throw 'failed to read credentials'
        }
        Set-BoxEnvironment $ghToken $claudeToken

        Initialize-BoxClone $dir $fullName
        Write-BoxStatus "starting Claude in $dir"
        Invoke-BoxClaude $dir $Rest
    } finally {
        Restore-BoxEnvironment $saved
        if ($ghToken) {
            Write-BoxStatus 'revoking the GitHub token'
            # it expires within an hour anyway, so a failed revoke is a warning, not an error
            try {
                Revoke-GitHubAppToken $ghToken
                Write-BoxStatus 'done: tokens removed from the environment and revoked'
            } catch {
                Write-Warning ("claude-box: couldn't revoke the GitHub token " +
                    "(it expires within an hour): $($_.Exception.Message)")
            }
        }
    }
}

Export-ModuleMember -Function Start-ClaudeBox
