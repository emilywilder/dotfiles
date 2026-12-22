#!/usr/bin/env just --justfile

set shell := ["zsh", "-cu"]
set windows-shell := ["pwsh.exe", "-NoLogo", "-Command"]
set unstable
set lists

platform := if which('wslinfo') != [] { "wsl" } else { os() }

# Create real folders, then link this computer's variants.
[unix]
install:
    mkdir -p -m 700 ~/.ssh
    mkdir -p ~/.config/1Password/ssh
    ln -sf {{platform}}.config ssh/.ssh/platform.config
    ln -sf "$(hostname -s).toml" 1password/.config/1Password/ssh/agent.toml

# Remove this computer's variants from the repo. Run after unstowing.
[unix]
uninstall:
    rm -f ssh/.ssh/platform.config 1password/.config/1Password/ssh/agent.toml

# Create real folders, then link with staux.
[windows]
install:
    New-Item -ItemType Directory -Force "$HOME/.ssh", "$env:LOCALAPPDATA/1Password/config/ssh" | Out-Null
    Remove-Item 1password/.config/1Password/ssh/agent.toml -ErrorAction Ignore
    New-Item -ItemType HardLink -Path 1password/.config/1Password/ssh/agent.toml -Value "1password/.config/1Password/ssh/$((hostname).ToLower()).toml" | Out-Null
    staux.ps1 -Dir . -Target $HOME -Stow ssh
    staux.ps1 -Dir 1password/.config -Target "$env:LOCALAPPDATA/1Password/config" -Stow 1Password

# Remove the staux links. Run this before updating the repo.
[windows]
uninstall:
    staux.ps1 -Dir . -Target $HOME -Delete ssh
    staux.ps1 -Dir 1password/.config -Target "$env:LOCALAPPDATA/1Password/config" -Delete 1Password
