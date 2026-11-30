if (Get-Command -CommandType Application -Name just -ErrorAction SilentlyContinue) {
    just --completions powershell | Out-String | Invoke-Expression
}
