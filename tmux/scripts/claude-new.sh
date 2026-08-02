#!/usr/bin/env bash
# Create a new claude window in the dedicated "claude" session, in dir $1.
# $2 controls how the window is revealed: "switch" (default) or "popup".
set -uo pipefail

SESSION="claude"
DIR="${1:-$PWD}"
ACTION="${2:-switch}"

# Launch claude as the window's command through a login shell (derived from the
# configured default-command) instead of send-keys. send-keys races the new
# pane's shell startup and can drop/prepend characters (e.g. "chexec claude").
# Running it as the command also means the window closes when claude exits.
LOGIN_SHELL="$(tmux show-options -gv default-command 2>/dev/null)"
[[ -z "$LOGIN_SHELL" ]] && LOGIN_SHELL="$(tmux show-options -gv default-shell 2>/dev/null) -l"
LAUNCH="$LOGIN_SHELL -c 'exec claude'"

# No -n on purpose: naming a window at creation disables automatic-rename for it,
# which would freeze the name. Leaving it unset lets automatic-rename-format
# (#{pane_title}) drive the name from claude's live title, like every other window.
if tmux has-session -t "=$SESSION" 2>/dev/null; then
  window="$(tmux new-window -P -F '#{session_name}:#{window_index}' \
    -t "$SESSION" -c "$DIR" "$LAUNCH")"
else
  window="$(tmux new-session -d -P -F '#{session_name}:#{window_index}' \
    -s "$SESSION" -c "$DIR" "$LAUNCH")"
fi

case "$ACTION" in
  popup)
    # new-window/new-session already made $window the session's active window,
    # so attaching to the session in a popup shows it.
    tmux display-popup -E -w 90% -h 90% "tmux attach-session -t '=$SESSION'"
    ;;
  *)
    tmux switch-client -t "$window"
    ;;
esac
