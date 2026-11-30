if (Test-Command -Name atuin) {
    # includes ctrl+r binding
    atuin init powershell | Out-String | Invoke-Expression
}
