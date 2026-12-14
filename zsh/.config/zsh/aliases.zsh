if which eza >/dev/null; then
    alias ls='eza --icons=auto'
    alias l='ls -lhM --git'
    alias lsd='l -D'
    alias lss='l --sort=size --color-scale=size'
    alias lst='l --sort=date --color-scale=age'
else
    alias ls='ls --color'
    alias l='ls -lh'
    alias lsd='l -d */'
    alias lss='l -rS'
    alias lst='l -rt'
fi
alias paths='echo ${PATH//:/\\n}'
if which nvim >/dev/null; then
    alias vi='nvim'
else
    alias vi='vim'
fi
alias diff='diff -u --color'
alias du-ls='du -sh -- * | sort -h'
