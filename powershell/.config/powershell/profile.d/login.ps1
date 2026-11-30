# env → profile → rc → [login] → logout
# :: Scope: $PROFILE.CurrentUserCurrentHost
# :: Configuration for interactive login shells
# > environment variables for applications that don't need their own module
#   and need to be interactive

# PAGER
# -F or --quit-if-one-screen
# -R or --RAW-CONTROL-CHARS
$env:LESS = '-FR'

# ask-copilot
$env:ASK_COPILOT_OP_REF = "op://Private/GitHub Copilot Requests/token"

# Claude Code options
$env:CLAUDE_CODE_USE_POWERSHELL_TOOL = 1
