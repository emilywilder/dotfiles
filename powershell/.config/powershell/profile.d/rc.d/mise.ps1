if (Test-Command -Name mise) {
    mise activate pwsh | Out-String | Invoke-Expression
}
