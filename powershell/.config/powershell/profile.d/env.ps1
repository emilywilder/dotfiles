# [env] → profile → rc → login → logout
# :: Scope: $PROFILE.CurrentUserAllHosts
# :: Configuration for all shells
# > XDG_* env vars
# > PAGER env var

# XDG BDS: https://specifications.freedesktop.org/basedir-spec/latest/
# user-specific data files
$env:XDG_DATA_HOME = Join-Path $HOME .local share
# user-specific configuration files
$env:XDG_CONFIG_HOME = Join-Path $HOME .config
# user-specific state files
$env:XDG_STATE_HOME = Join-Path $HOME .local state
# user-specific non-essential data files
$env:XDG_CACHE_HOME = Join-Path $HOME .cache

# less is more
if (Get-Command less -ErrorAction SilentlyContinue) { $env:PAGER = 'less' }
