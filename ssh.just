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
    if [ -f "1password/.config/1Password/ssh/$(hostname -s).toml" ]; then \
        ln -sf "$(hostname -s).toml" 1password/.config/1Password/ssh/agent.toml; \
    else \
        rm -f 1password/.config/1Password/ssh/agent.toml; \
    fi

# Remove this computer's variants from the repo. Run after unstowing.
[unix]
uninstall:
    rm -f ssh/.ssh/platform.config 1password/.config/1Password/ssh/agent.toml

[windows]
install:
    New-Item -ItemType Directory -Force "$HOME/.ssh" | Out-Null
    staux -Dir . -Target $HOME -Restow ssh 1password

[windows]
uninstall:
    staux -Dir . -Target $HOME -Delete ssh 1password
