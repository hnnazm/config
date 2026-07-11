#!/usr/bin/env bash
# Create a new claude window in the dedicated "claude" session, in dir $1.
set -uo pipefail

SESSION="claude"
DIR="${1:-$PWD}"

# No -n on purpose: naming a window at creation disables automatic-rename for it,
# which would freeze the name. Leaving it unset lets automatic-rename-format
# (#{pane_title}) drive the name from claude's live title, like every other window.
if tmux has-session -t "=$SESSION" 2>/dev/null; then
  window="$(tmux new-window -P -F '#{session_name}:#{window_index}' \
    -t "$SESSION" -c "$DIR")"
else
  window="$(tmux new-session -d -P -F '#{session_name}:#{window_index}' \
    -s "$SESSION" -c "$DIR")"
fi

tmux send-keys -t "$window" "exec claude" Enter
tmux switch-client -t "$window"
