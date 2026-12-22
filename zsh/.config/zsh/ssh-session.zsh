# In an SSH session on Linux, use the forwarded agent for Git and signing
if [[ $OSTYPE == linux* && -n ${SSH_CONNECTION:-} ]]; then
    export GIT_CONFIG_COUNT=2
    export GIT_CONFIG_KEY_0=core.sshCommand GIT_CONFIG_VALUE_0=ssh
    export GIT_CONFIG_KEY_1=gpg.ssh.program GIT_CONFIG_VALUE_1=ssh-keygen
fi
