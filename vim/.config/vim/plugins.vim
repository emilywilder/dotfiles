" Plugins installed by nix

let s:nix_profile = '/etc/profiles/per-user/' . $USER
let s:nix_vim_plugins = s:nix_profile . '/share/vim-plugins'

if isdirectory(s:nix_vim_plugins . '/vim-transparent')
    execute 'set runtimepath+=' . fnameescape(s:nix_vim_plugins . '/vim-transparent')
endif
