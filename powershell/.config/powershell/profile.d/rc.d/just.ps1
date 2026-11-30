if (Test-Command -Name just) {
    just --completions powershell | Out-String | Invoke-Expression
}
