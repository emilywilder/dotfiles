if (Get-Command -CommandType Application -Name direnv -ErrorAction SilentlyContinue) {
    direnv hook pwsh | Out-String | Invoke-Expression
}
