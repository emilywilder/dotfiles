if (Test-Command -Name glow) {
    glow completion powershell | Out-String | Invoke-Expression
}
