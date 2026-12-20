# 1Password CLI shell plugins (https://developer.1password.com/docs/cli/shell-plugins/)
if (( $+commands[op] )); then
    local plugins=${XDG_CONFIG_HOME:-$HOME/.config}/op/plugins.sh
    [[ -r $plugins ]] && source $plugins
fi
