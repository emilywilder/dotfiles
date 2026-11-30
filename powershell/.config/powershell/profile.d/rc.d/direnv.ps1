if (Test-Command -Name direnv) {
    direnv hook pwsh | Out-String | Invoke-Expression
}
