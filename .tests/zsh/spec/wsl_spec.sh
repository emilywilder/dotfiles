# shellcheck shell=sh
# zsh/.config/zsh/wsl.zsh. Needs WSL with Windows interop; skipped anywhere else.
# Most examples replace cmd.exe with a script printing chosen lines; wslpath is always real.

Describe 'wsl.zsh'
  Skip if 'not in WSL, or Windows interop is off' not_wsl

  use_wsl_script() { SRC="$ZSH_CONFIG/wsl.zsh"; }
  BeforeAll 'use_wsl_script'
  BeforeEach 'make_fake'
  AfterEach 'remove_fake'

  Describe 'the file'
    It 'has valid syntax'
      When run zsh -n "$SRC"
      The status should be success
    End

    It 'has no CR characters'
      When run grep -c "$(printf '\r')" "$SRC"
      The output should eq 0
      The status should be failure
    End
  End

  Describe 'with the real cmd.exe'
    exported_real() { clean_zsh "unset $1; source \$SRC; printenv $1"; }
    # The value, asked for one variable at a time
    windows_path() {
      raw=$(cd /mnt/c && cmd.exe /c "echo %$1%" </dev/null 2>/dev/null)
      wslpath -u "${raw%"$(printf '\r')"}"
    }

    Parameters
      ProgramData           ProgramData
      ALLUSERSPROFILE       ALLUSERSPROFILE
      USERPROFILE           USERPROFILE
      APPDATA               APPDATA
      LOCALAPPDATA          LOCALAPPDATA
      OneDrive              OneDrive
      ProgramFiles          ProgramFiles
      ProgramW6432          ProgramW6432
      CommonProgramFiles    CommonProgramFiles
      CommonProgramW6432    CommonProgramW6432
      ProgramFilesW32       'ProgramFiles(x86)'
      CommonProgramFilesW32 'CommonProgramFiles(x86)'
    End

    It "sets $1 to the folder Windows reports"
      When call exported_real "$1"
      The output should eq "$(windows_path "$2")"
      The output should be directory
    End
  End

  Describe 'reading cmd.exe output'
    exported() { fake_zsh "unset $1; source \$SRC >/dev/null 2>&1; printenv $1 || print '<unset>'"; }

    # description, variable, line from cmd.exe, expected value
    Parameters
      'spaces'                   OneDrive        'OneDrive=C:\One Drive - Org'  '/mnt/c/One Drive - Org'
      'one = in the value'       APPDATA         'APPDATA=C:\a=b'               '/mnt/c/a=b'
      '== in the value'          APPDATA         'APPDATA=C:\a==b'              '/mnt/c/a==b'
      'a trailing = in a value'  APPDATA         'APPDATA=C:\a='                '/mnt/c/a='
      'an empty value'           ProgramData     'ProgramData='                 '<unset>'
      'glob characters'          APPDATA         'APPDATA=C:\a [1] *?'          '/mnt/c/a [1] *?'
      'a dollar and backticks'   APPDATA         'APPDATA=C:\$HOME `id`'        '/mnt/c/$HOME `id`'
      'ProgramFiles(x86)'        ProgramFilesW32 'ProgramFiles(x86)=C:\P (x86)' '/mnt/c/P (x86)'
      'CommonProgramFiles(x86)'  CommonProgramFilesW32 'CommonProgramFiles(x86)=C:\P\C' '/mnt/c/P/C'
      'a lowercase name'         ProgramFiles    'programfiles=C:\p'            '/mnt/c/p'
      'a longer name'            APPDATA         'APPDATAX=C:\a'                '<unset>'
      'a pattern as the name'    APPDATA         '*=C:\a'                       '<unset>'
      'an unlisted name'         SOMETHING       'SOMETHING=C:\a'               '<unset>'
    End

    It "handles $1"
      fake_cmd "$3"
      When call exported "$2"
      The output should eq "$4"
    End
  End

  # cmd.exe reads stdin unless it's redirected, so this needs the real one
  Describe 'stdin'
    typed_ahead() { printf 'typed-ahead\n' | SRC="$SRC" zsh -f -c 'source $SRC; cat'; }

    It 'is left for the shell that sources the file'
      When call typed_ahead
      The output should eq 'typed-ahead'
    End
  End

  # Its own group: Parameters above applies to every example in its group
  Describe 'reading several lines'
    It 'reads every one, including the last'
      fake_cmd 'APPDATA=C:\a' 'OneDrive=C:\b'
      When call fake_zsh 'source $SRC; print -r -- $APPDATA $OneDrive'
      The output should eq '/mnt/c/a /mnt/c/b'
    End
  End

  Describe 'side effects'
    setup_output() { fake_cmd 'APPDATA=C:\a' 'Path=C:\Windows'; }
    BeforeEach 'setup_output'

    It 'prints nothing'
      When call fake_zsh 'source $SRC'
      The output should eq ''
      The error should eq ''
    End

    It 'leaves PATH alone'
      When call fake_zsh 'before=$PATH; source $SRC; [[ $PATH == $before ]]'
      The status should be success
    End

    It 'leaks no variables'
      When call fake_zsh 'unset names _split name value line; source $SRC
        for v in names _split name value line; do (( ${(P)+v} )) && print $v; done; true'
      The output should eq ''
    End

    It 'creates no globals by accident'
      When call fake_zsh 'setopt warncreateglobal; source $SRC'
      The error should eq ''
    End

    It "does not overwrite the caller's \$names"
      When call fake_zsh 'names=mine; source $SRC; print -r -- "$names"'
      The output should eq 'mine'
    End

    Describe 'under other shell options'
      Parameters:value nounset errexit extendedglob shwordsplit ksharrays globsubst nomatch

      It "works with setopt $1"
        When call fake_zsh "unset APPDATA; setopt $1; source \$SRC >/dev/null 2>&1; printenv APPDATA"
        The output should eq '/mnt/c/a'
      End
    End
  End

  Describe 'the guard'
    # PATH holding only `which`, plus whatever each example adds
    setup_bare() { mkdir "$fake/only"; ln -s "$(command -v which)" "$fake/only/which"; }
    BeforeEach 'setup_bare'
    bare_zsh() { clean_zsh 'path=($FAKE/only); rehash; source $SRC'; }

    It 'does nothing without wslpath and cmd.exe'
      When call bare_zsh
      The status should be success
      The output should eq ''
      The error should eq ''
    End

    It 'does nothing without cmd.exe'
      ln -s "$(command -v wslpath)" "$fake/only/wslpath"
      When call bare_zsh
      The status should be success
      The output should eq ''
      The error should eq ''
    End

    It 'is silent when cmd.exe prints nothing'
      fake_cmd
      When call fake_zsh 'source $SRC'
      The status should be success
      The output should eq ''
      The error should eq ''
    End
  End
End
