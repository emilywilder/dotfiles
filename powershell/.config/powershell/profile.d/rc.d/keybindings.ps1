# Start with emacs readline (this includes ^D exit)
Set-PSReadLineOption -EditMode Emacs

# Use arrow keys to move between words
Set-PSReadlineKeyHandler -Key Ctrl+LeftArrow -Function BackwardWord
Set-PSReadlineKeyHandler -Key Ctrl+RightArrow -Function ForwardWord
