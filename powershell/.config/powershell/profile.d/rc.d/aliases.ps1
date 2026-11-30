if ($IsWindows) {
    $ScoopFind = Join-Path $HOME scoop shims find.exe
    if (Test-Path $ScoopFind) {
        Set-Alias -Name find -Value $ScoopFind
    }
    Remove-Variable ScoopFind
}
