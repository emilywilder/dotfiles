# [env] → profile → rc → login → logout
# :: Configuration for all shells
# > XDG_* env vars
# > PAGER and EDITOR env vars

# XDG BDS: https://specifications.freedesktop.org/basedir-spec/latest/
# :: user-specific data files
$env:XDG_DATA_HOME = Join-Path $HOME .local share
# :: user-specific configuration files
$env:XDG_CONFIG_HOME = Join-Path $HOME .config
# :: user-specific state files
$env:XDG_STATE_HOME = Join-Path $HOME .local state
# :: user-specific non-essential data files
$env:XDG_CACHE_HOME = Join-Path $HOME .cache

# less is more
if (Test-Command -Name less) { $env:PAGER = 'less' }

# nvim, falling back to vim
if (Test-Command -Name nvim) { $env:EDITOR = 'nvim' }
elseif (Test-Command -Name vim) { $env:EDITOR = 'vim' }

# let scripts know what shell we are using
$env:SHELL = [Environment]::ProcessPath

# pwsh has no equivalent for umask
# umask 022
