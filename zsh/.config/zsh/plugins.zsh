# where to look for plugins installed via nix/home-manager
NIX_USER_PROFILE_ROOT=/etc/profiles/per-user/$USERNAME

# https://github.com/Aloxaf/fzf-tab
_fzf_plugin="${NIX_USER_PROFILE_ROOT}/share/fzf-tab/fzf-tab.plugin.zsh"
if (which fzf >/dev/null) && (test -f "$_fzf_plugin") ; then
    source "$_fzf_plugin"
    # preview directory's content with eza when completing cd
    zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza --icons=always --width=1 --color=always $realpath'
fi

source $ZDOTDIR/plugins/zsh-functional/functional.plugin.zsh
