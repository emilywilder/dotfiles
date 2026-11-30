if (Get-Command -CommandType Application -Name atuin -ErrorAction SilentlyContinue) {
    # includes ctrl+r binding
    atuin init powershell | Out-String | Invoke-Expression
}
