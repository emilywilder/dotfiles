#!/usr/bin/env just --justfile

set shell := ["zsh", "-cu"]
set windows-shell := ["pwsh.exe", "-NoLogo", "-Command"]

# Module for GNU stow recipes.
[unix]
[group("modules")]
mod stow
# Module for git recipes.
[group("modules")]
mod git
# Module for SSH and 1Password recipes.
[group("modules")]
mod ssh
# Module for Claude Code recipes.
[group("modules")]
mod claude

[private]
default:
    @just --list

[unix]
install: git::install ssh::install claude::install stow::install

[unix]
uninstall: stow::uninstall ssh::uninstall git::uninstall

# Only git, ssh and claude for now: stow has no Windows recipes yet.
[windows]
install: git::install ssh::install claude::install

[windows]
uninstall: claude::uninstall ssh::uninstall git::uninstall

# Run all tests.
[group("tests")]
test: test-pwsh

# Run the zsh (ShellSpec) tests; needs shellspec on PATH.
[unix]
[group("tests")]
test-zsh *ARGS:
    nix shell nixpkgs#shellspec -c shellspec -c .tests/zsh {{ARGS}}

# Run the PowerShell (Pester) tests, e.g. `just test-pwsh -Tag Unit`.
[group("tests")]
test-pwsh *ARGS:
    pwsh -NoProfile -File .tests/powershell/Invoke-Tests.ps1 {{ARGS}}
