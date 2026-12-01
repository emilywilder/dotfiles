# env → [profile] → rc → login → logout
# :: Configuration for login shells (all shells in pwsh)
# > path variables

$_path = @(
# home based bin paths
    Join-Path $HOME bin
    Join-Path $HOME .local bin
    Join-Path $HOME .cargo bin
# home based pwsh scripts
    Join-Path $HOME .local share powershell Scripts
)

# macOS specific
if ($IsMacOS) {
    $_path += @(
    # MacPorts
        Join-Path / opt local bin
        Join-Path / opt local sbin
    # texlive
        Join-Path / Library TeX texbin
    # JetBrains Toolbox
        Join-Path $HOME Library 'Application Support' JetBrains Toolbox scripts
    )
}

# ignore case on windows
$comparer = $IsWindows ? [StringComparer]::OrdinalIgnoreCase : [StringComparer]::Ordinal
# store paths in a HashSet (only stores unique values)
$seen = [System.Collections.Generic.HashSet[String]]::new($comparer)
$env:PATH = @(
    # user specific paths
        $_path
    # existing paths
        $env:PATH -split [System.IO.Path]::PathSeparator
    ) |
        # filter by whether we've seen the path before (using $seen's comparer).
        # trim the end path char so we don't double count if one entry has it and another doesn't.
        Where-Object { $_ -and $seen.Add($_.TrimEnd('/', '\')) } |
        # join using path sep
        Join-String -Separator ([System.IO.Path]::PathSeparator)

# mise rebuilds PATH from __MISE_ORIG_PATH, which a shell inherits from its parent with the
# parent's duplicates still in it. Clean it the same way, or mise puts the duplicates back.
# [AI:Claude]
if ($env:__MISE_ORIG_PATH) {
    $seen = [System.Collections.Generic.HashSet[String]]::new($comparer)
    $env:__MISE_ORIG_PATH = $env:__MISE_ORIG_PATH -split [System.IO.Path]::PathSeparator |
        Where-Object { $_ -and $seen.Add($_.TrimEnd('/', '\')) } |
        Join-String -Separator ([System.IO.Path]::PathSeparator)
}

Remove-Variable _path, comparer, seen
