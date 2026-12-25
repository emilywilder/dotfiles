# dotfiles

Personal configuration for zsh, PowerShell, git, terminals and editors, shared
across macOS, Linux/NixOS, WSL and Windows. Everything follows the
[XDG Base Directory](https://specifications.freedesktop.org/basedir-spec/latest/)
layout, so almost all files live under `~/.config`.

## Layout

Each top-level directory is a [GNU Stow](https://www.gnu.org/software/stow/)
package whose contents mirror `$HOME`. For example, `git/.config/git/config`
is linked to `~/.config/git/config`.

| Package     | What it configures                                                   |
| ----------- | -------------------------------------------------------------------- |
| `zsh`       | zsh startup chain, aliases, autoloaded functions, plugins            |
| `powershell`| PowerShell profile (mirrors the zsh startup chain) and `Emily.PowerShell.*` modules |
| `git`       | git config, global ignores, signing keys, per-platform overrides     |
| `vim`, `nvim` | Vim (XDG-relocated) and Neovim                                     |
| `kitty`, `ghostty` | Terminal emulators, kitty themes and sessions                |
| `tmux`      | tmux                                                                 |
| `atuin`     | Shell history                                                        |
| `direnv`    | direnv config and custom layouts (e.g. `layout_uv`)                  |
| `omp`       | oh-my-posh prompt themes (Catppuccin)                                |
| `dircolors`, `eza` | `ls`/`eza` colours                                            |
| `glow`      | Markdown viewer                                                      |
| `nix`, `nixpkgs` | Nix and nixpkgs user config                                     |
| `claude`    | Claude Code instructions shared by every project (`~/.claude/rules`) |

Repo tooling lives in dot-files and dot-folders at the root, which stow
ignores (`.stow-local-ignore`):

- `justfile`, `stow.just`, `git.just`: install, uninstall and test recipes
- `flake.nix` / `.envrc`: dev shell with `stow` and `just` (loaded by direnv)
- `.tests/`: Pester tests for PowerShell, ShellSpec tests for zsh

Standalone commands that don't need to run inside the shell (such as
`git-stash-backup`, `git-email-migrate` and `git-find-by-remote`) live in
[scripts](https://github.com/emilywilder/scripts), not here.

## Requirements

- [`just`](https://github.com/casey/just)
- GNU Stow (macOS/Linux)
- zsh, used as the recipe shell on Unix
- PowerShell 7+ for the PowerShell profile and tests

With Nix and direnv installed, `direnv allow` provides `stow` and `just`
from the flake dev shell. Without direnv, run `nix develop`.

## Install

### macOS / Linux / WSL

```sh
git clone <repo-url> ~/src/dotfiles
cd ~/src/dotfiles
just install
```

The clone location is up to you; stow links into `$HOME` from wherever the
repo lives.

`just install` will:

1. Link the platform-specific git config (`macos.config`, `wsl.config`, …)
   to `git/.config/git/local.config`.
2. Remove a stale atuin `config.toml` if one would block stow.
3. Stow every package into `$HOME`.

`just uninstall` reverses this. Stow recipes accept package names to work on
a subset:

```sh
just stow restow zsh git     # relink selected packages
just stow check              # report files that would make stow fail
just stow adopt nvim         # pull existing files into the repo, then link
```

zsh is bootstrapped by `~/.zshenv` (a link to `~/.config/zsh/.zshenv`), which
sets the XDG variables and `ZDOTDIR=~/.config/zsh`.

### Windows

GNU Stow isn't available on Windows, so two companion projects fill in:

- **[winfiles](https://github.com/emilywilder/winfiles)** configures the
  machine. Among other things, it replaces PowerShell's default profile files
  with stubs that load the profile from `~/.config/powershell`, and points the
  CurrentUser module folder and `PSModulePath` at
  `~/.local/share/powershell/Modules`.
- **[staux](https://github.com/emilywilder/staux)** is a Stow-style package
  manager for Windows. It links a package's contents into a target folder
  using junctions for directories and hard links for files, so it needs no
  administrator rights or Developer Mode.

With winfiles applied and `staux` available as a command, run `just install` to
link the Windows git, SSH, 1Password and Claude Code configs, then use staux to link the
`powershell` package into your home folder:

| Repo path                                         | Linked to                             |
| ------------------------------------------------- | ------------------------------------- |
| `powershell/.config/powershell`                   | `~/.config/powershell`                |
| `powershell/.local/share/powershell/Modules/*`    | `~/.local/share/powershell/Modules/`  |

Hard links only work within one volume, so the repo and your home folder must
be on the same drive. Because junctions point into the checkout, changes on
the checked-out branch take effect in new shells straight away.

## Shell startup

Both shells use the same phases, so behaviour stays aligned between them:

| Phase   | zsh          | PowerShell (`profile.d/`) | Purpose                              |
| ------- | ------------ | ------------------------- | ------------------------------------ |
| env     | `.zshenv`    | `env.ps1`                 | XDG paths, `PAGER`, `EDITOR`         |
| profile | `.zprofile`  | `profile.ps1`             | Login-shell setup                    |
| rc      | `.zshrc`     | `rc.ps1` + `rc.d/*.ps1`   | Interactive: prompt, colours, keybindings, atuin, fzf, direnv, just, glow |
| login   | `.zlogin`    | `login.ps1`               | After rc in interactive login shells |
| logout  | —            | `logout.ps1`              | On exit                              |

PowerShell's entry point is `profile.ps1` (CurrentUserAllHosts); the
host-specific `Microsoft.PowerShell_profile.ps1` is intentionally empty. The
rule for PowerShell: if it changes the session, it is dot-sourced from
`profile.d/`; if it adds a command, it goes in a module.

### PowerShell modules

| Module                      | Provides                                       |
| --------------------------- | ---------------------------------------------- |
| `Emily.PowerShell.Common`   | `Test-InteractiveShell`, `Test-Command`, `Get-TrustedOp` |
| `Emily.PowerShell.Aliases`  | `ls`, `l`, `lsd`, `lss`, `lst`, `diff`, `find`, `vi` |
| `Emily.PowerShell.Functions`| `paths`, `Format-Size`, `dus`                  |
| `Emily.PowerShell.GitHub`   | `gh` wrapper                                   |
| `Emily.PowerShell.Claude`   | `Start-ClaudeBox` (alias `claude-box`)         |

## Tests

```sh
just test                    # all tests (currently PowerShell)
just test-pwsh -Tag Unit     # Pester; needs Pester 6
just test-zsh                # ShellSpec via nix shell (Unix only)
```

The PowerShell tests run in a fresh `pwsh -NoProfile` against the repo's
files, never the deployed copies. `Unit` tests the modules with external
programs stubbed; `Profile` loads the whole profile with a throwaway home
directory. Install Pester with `Install-PSResource Pester -Scope CurrentUser`.
