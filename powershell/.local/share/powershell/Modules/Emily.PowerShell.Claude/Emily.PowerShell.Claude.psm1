# Emily.PowerShell.Claude Module

# Signs the app's JWT in-process, so the private key never appears in another program's arguments,
# and asks for a token limited to the given repos and permissions.
# JWT parts are base64url without padding (RFC 7515); Base64Url needs .NET 9, i.e. PowerShell 7.5+.
# [AI:Claude]
function New-GitHubAppToken([string]$Pem, [long]$AppId, [string]$InstallationId, [string[]]$Repositories, [hashtable]$Permissions) {
    $utf8 = [Text.Encoding]::UTF8
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $head = [Buffers.Text.Base64Url]::EncodeToString($utf8.GetBytes('{"alg":"RS256","typ":"JWT"}'))
    $body = [Buffers.Text.Base64Url]::EncodeToString($utf8.GetBytes((@{ iat = $now - 60; exp = $now + 540; iss = $AppId } | ConvertTo-Json -Compress)))
    $rsa = [Security.Cryptography.RSA]::Create()
    try {
        $rsa.ImportFromPem($Pem)
        $sig = $rsa.SignData($utf8.GetBytes("$head.$body"), 'SHA256', [Security.Cryptography.RSASignaturePadding]::Pkcs1)
    } finally { $rsa.Dispose() }
    (Invoke-RestMethod -Method Post -Uri "https://api.github.com/app/installations/$InstallationId/access_tokens" `
        -Headers @{ Authorization = "Bearer $head.$body.$([Buffers.Text.Base64Url]::EncodeToString($sig))"; Accept = 'application/vnd.github+json' } `
        -ContentType application/json `
        -Body (@{ repositories = $Repositories; permissions = $Permissions } | ConvertTo-Json -Compress)).token
}

function claude-box {
    [CmdletBinding()]
    # - [A-Za-z0-9] first means the name can't start with - (read as an option) or . (so not . or ..)
    # - \z, not $: in .NET, $ also matches before a final newline
    # - Options = 'None' makes it case-sensitive. Ignoring case, [A-Za-z] also matches K (U+212A) and İ (U+0130)
    # - A failed ValidatePattern stops the call before the body runs
    param(
        [Parameter(Mandatory)]
        [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9._-]*\z', Options = 'None')]
        [string]$Repo,

        [Parameter(ValueFromRemainingArguments)]
        [string[]]$Rest
    )

    $ErrorActionPreference = 'Stop'

    $op = Get-TrustedOp

    # save the current env variables we remove so we can restore them once we are done
    $saved = @{}
    foreach ($k in 'GH_TOKEN', 'CLAUDE_CODE_OAUTH_TOKEN', 'WSLENV') {
        $saved[$k] = [Environment]::GetEnvironmentVariable($k)
    }

    $tok = $null
    try {
        $ghExe = Get-Command gh -CommandType Application | Select-Object -First 1
        $pem = & $op document get "GitHub App - Claude" --vault Private | Out-String
        $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($pem))
        $appID = & $op read "op://Private/GitHub App - Claude/App ID"
        $insID = & $op read "op://Private/GitHub App - Claude/Installation ID"
        # generate an installation access token for using my claude github app (GH_TOKEN)
        $tok = New-GitHubAppToken -Pem $pem -AppId $appID -InstallationId $insID `
            -Repositories $Repo -Permissions @{ contents = 'write' ; pull_requests = 'write' }
        Remove-Variable pem, b64, appID, insID
        # get a custom OAUTH token for claude to use inside the WSL isntance
        $claudeTok = & $op read "op://AI Agents/Claude Code - claude-box/token"
        # check that we have both tokens
        if (-not $tok -or -not $claudeTok) {
            throw 'failed to read credentials'
        }
        # set them to the supported env variables
        $env:GH_TOKEN = $tok
        $env:CLAUDE_CODE_OAUTH_TOKEN = $claudeTok
        # pass these env variables directly from windows to the WSL instance with no middle process
        $env:WSLENV = "GH_TOKEN/u:CLAUDE_CODE_OAUTH_TOKEN/u"

        $dir = "/home/claude/code/$Repo"
        # pass dir and Repo as arguments to sh instead of being interpreted as shell code
        wsl -d claude-box --exec sh -c 'test -d "$1" || gh repo clone "emilywilder/$2" "$1"' sh $dir $Repo
        wsl -d claude-box --cd $dir -- claude @Rest
    } finally {
        foreach ($k in $saved.Keys) {
            [Environment]::SetEnvironmentVariable($k, $saved[$k] ?? [NullString]::Value)
        }
        if ($tok) {
            Invoke-RestMethod -Method Delete -Uri https://api.github.com/installation/token `
                -Headers @{ Authorization = "Bearer $tok" } -ErrorAction Continue
        }
    }
}

Export-ModuleMember -Function * -Alias *
