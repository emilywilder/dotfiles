if (Get-Command -CommandType Application -Name glow -ErrorAction SilentlyContinue) {
    glow completion powershell | Out-String | Invoke-Expression
}
