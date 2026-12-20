export COLORTERM=truecolor
export CLICOLOR

# FreeBSD ls
# see https://man.freebsd.org/cgi/man.cgi?ls for details

# GNU ls
# see `dircolors -p` for information on format

# set and export LS_COLORS with dircolors if available
if (( $+commands[dircolors] )); then
    eval $(dircolors $XDG_CONFIG_HOME/dircolors/emily256.dircolors)
fi

# eza
if (( $+commands[eza] )); then
    # on macOS eza sets the config dir to ~/Library/Application Support/eza
    # force to use XDG for all platforms
    export EZA_CONFIG_DIR="$XDG_CONFIG_HOME/eza"
    # ignore LS_COLORS when using a theme
    if [ -f ${EZA_CONFIG_DIR}/theme.yml ]; then
        unset LS_COLORS
    fi
fi
