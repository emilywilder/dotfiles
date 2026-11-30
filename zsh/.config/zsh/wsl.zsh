if which wslinfo >/dev/null; then
  export ALLUSERSPROFILE="/mnt/c/ProgramData"
  export APPDATA="/mnt/c/Users/${USERNAME}/AppData/Roaming"
  export CommonProgramFiles="/mnt/c/Program Files/Common Files"
  export CommonProgramFilesW32="/mnt/c/Program Files (x86)/Common Files"
  export CommonProgramW6432="/mnt/c/Program Files/Common Files"
  export LOCALAPPDATA="/mnt/c/Users/${USERNAME}/AppData/Local"
  export OneDrive="/mnt/c/Users/${USERNAME}/OneDrive"
  export ProgramData="/mnt/c/ProgramData"
  export ProgramFiles="/mnt/c/Program Files"
  export ProgramFilesW32="/mnt/c/Program Files (x86)"
  export ProgramW6432="/mnt/c/Program Files"
  export USERPROFILE="/mnt/c/Users/${USERNAME}"
fi
