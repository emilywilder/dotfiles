" Plugins installed by nix

let s:nix_profile = '/etc/profiles/per-user/' . $USER
let s:nix_vim_plugins = s:nix_profile . '/share/vim-plugins'

for s:plugin in ['vim-transparent', 'xoria256']
    let s:plugin_dir = s:nix_vim_plugins . '/' . s:plugin
    if isdirectory(s:plugin_dir)
        execute 'set runtimepath+=' . fnameescape(s:plugin_dir)
    endif
endfor
