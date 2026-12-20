#!/usr/bin/env zsh

if (( $+commands[fzf] )); then
    eval "$(fzf --zsh)"
fi
