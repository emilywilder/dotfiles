if (Get-Command -CommandType Application fzf -ErrorAction SilentlyContinue) {
    Import-Module -Name PSFzf
    if (Get-Module -Name PSFzf) {
        # replace 'Ctrl+t' and 'Ctrl+r' with your preferred bindings:
        Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordReverseHistory 'Ctrl+r'
        Set-PsFzfOption -TabExpansion
        # Start with visible preview on the right
        # Doesn't work yet: https://github.com/kelleyma49/PSFzf/issues/380
        # Set-PsFzfOption -TabCompletionPreviewWindow 'right|down|hidden'

        Set-PSReadLineKeyHandler -Key Tab -ScriptBlock { Invoke-FzfTabCompletion }
    }
}
