#!/usr/bin/env just --justfile

set shell := ["zsh", "-cu"]
set windows-shell := ["pwsh.exe", "-NoLogo", "-Command"]

[private]
default:
    @just --list claude

# Create real folders, so Claude Code's own data never lands in the repo.
[unix]
install:
    mkdir -p ~/.claude/skills

# Create real folders, then link the shared instructions.
[windows]
install:
    New-Item -ItemType Directory -Force "$HOME/.claude/skills" | Out-Null
    staux -Dir . -Target $HOME -Restow claude

[windows]
uninstall:
    staux -Dir . -Target $HOME -Delete claude
