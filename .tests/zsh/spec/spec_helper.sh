# shellcheck shell=sh
# Helpers for the zsh specs. The script under test always runs in its own `zsh -f`, so
# ShellSpec's shell options and your .zshrc don't affect it.

# The zsh config being tested
ZSH_CONFIG="$SHELLSPEC_PROJECT_ROOT/../../zsh/.config/zsh"

not_wsl() { ! command -v wslinfo >/dev/null 2>&1 || ! command -v cmd.exe >/dev/null 2>&1; }

# A folder to put stand-in programs in
make_fake() { fake=$(mktemp -d); }
remove_fake() { rm -rf "$fake"; }

# Makes a cmd.exe that prints the given lines with Windows line endings
fake_cmd() {
  : > "$fake/out"
  if [ $# -gt 0 ]; then printf '%s\r\n' "$@" > "$fake/out"; fi
  printf '%s\n' '#!/bin/sh' 'cat "${0%/*}/out"' > "$fake/cmd.exe"
  chmod +x "$fake/cmd.exe"
}

# Runs zsh code in a clean zsh with $SRC set to the script under test.
# stdin is closed because the real cmd.exe reads it, which would eat ShellSpec's input.
clean_zsh() { SRC="$SRC" FAKE="${fake:-}" zsh -f -c "$1" </dev/null; }

# The same, with the stand-ins ahead of the real programs
fake_zsh() { clean_zsh 'path=($FAKE $path); rehash; '"$1"; }
