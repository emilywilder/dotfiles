#!/usr/bin/env just --justfile

set shell := ["zsh", "-cu"]
set windows-shell := ["pwsh.exe", "-NoLogo", "-Command"]
set unstable # for which() and lists
set lists

# WSL switches
platform := if which('wslinfo') != [] { "wsl" } else { os() }

git_local_config := "local.config"

[private]
default:
    @just --list git

# Add platform specific git config options.
[unix]
[working-directory: "git/.config/git"]
link-gitconfig:
    ln -sf {{platform}}.config {{git_local_config}}

# Add platform specific git config options.
[windows]
[working-directory: "git/.config/git"]
link-gitconfig:
    New-Item -ItemType HardLink -Path "{{git_local_config}}" -Value "{{platform}}.config" -Force

# Remove localized git config options.
[working-directory: "git/.config/git"]
unlink-gitconfig:
    rm {{git_local_config}}

# Perform all necessary git operations for dotfiles to function.
install: link-gitconfig

# Remove git specific configurations.
uninstall: unlink-gitconfig
