if (Test-Command -Name fzf) {
    Import-Module -Name PSFzf -ErrorAction Ignore
    if (Get-Module -Name PSFzf) {
        Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t'
        Set-PsFzfOption -TabExpansion
        # Start with visible preview on the right
        # Doesn't work yet: https://github.com/kelleyma49/PSFzf/issues/380
        # Set-PsFzfOption -TabCompletionPreviewWindow 'right|down|hidden'

        Set-PSReadLineKeyHandler -Key Tab -ScriptBlock { Invoke-FzfTabCompletion }
    }
}
