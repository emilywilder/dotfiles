# Emily.PowerShell.Aliases Module
# Emily's custom command aliases

# Removes a built-in alias so a function of the same name can take its place
# (aliases take precedence over functions during command lookup)
# [AI:Claude]
function Remove-BuiltinAlias([string]$Name) {
    Remove-Item -Path "alias:$Name" -Force -ErrorAction Ignore
    Remove-Alias -Name $Name -Scope Global -Force -ErrorAction Ignore
}

# Test if a command exists
function Test-Command([string]$Name) {
    Get-Command -CommandType Application -Name $Name -ErrorAction Ignore
}
