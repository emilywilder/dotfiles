if (( ${+commands[wslpath]} && ${+commands[cmd.exe]} )); then
    () {
        # don't use ksharrays here
        emulate -L zsh

        local -a names=(
            'ProgramData'
        # user profile paths
            'ALLUSERSPROFILE'
            'USERPROFILE'
            'APPDATA'
            'LOCALAPPDATA'
            'OneDrive'
        # Program Files
            'ProgramFiles'
            'ProgramW6432'
            'CommonProgramFiles'
            'CommonProgramW6432'
        # Program Files (x86)
            'ProgramFiles(x86)'
            'CommonProgramFiles(x86)'
        )

        # for read:
        #   -r          Raw mode. (doesn't strip the '\' characters)
        #   -d $'\r'    Terminate input on CR instead of LF
        local line
        cmd.exe /c set </dev/null 2>/dev/null | while read -r -d$'\r' line; do
            # split the line into an array separated by '=', keeping spaces between delims
            #   @    In double quotes, array elements are put into separate words.
            local -a _split=( "${(@s:=:)line}" )
            # the name is the first item
            local name=$_split[1]
            # the value is everything after that. (join with '=' from index 1 to the end)
            local value=${(j:=:)_split[@]:1}
            # if we have a value and name is a member of names
            # for the array test:
            #    M          keep only the elements that match, instead of removing them
            #    :#$name    match the whole element; $name is literal (no $~), so '(x86)' isn't a pattern
            if [[ -n $value && -n ${(M)names:#$name} ]]; then
                # replace '(x86)' with 'W32' since ZSH can't use parenthesis for environment variable names
                export "${name/\(x86\)/W32}=$(wslpath -u $value)"
            fi
        done
    }
fi

# No Windows programs here, as in an SSH session: use the Linux ones
if [[ -r /proc/version && $(</proc/version) == *[Mm]icrosoft* ]] && (( ! ${+commands[ssh.exe]} )); then
    export GIT_CONFIG_COUNT=2
    export GIT_CONFIG_KEY_0=core.sshCommand GIT_CONFIG_VALUE_0=ssh
    export GIT_CONFIG_KEY_1=gpg.ssh.program GIT_CONFIG_VALUE_1=ssh-keygen
fi
