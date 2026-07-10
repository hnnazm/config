#!/usr/bin/env bash
# Jump between claude windows in the "claude" session.
set -uo pipefail

SESSION="claude"

if ! tmux has-session -t "=$SESSION" 2>/dev/null; then
  echo "No '$SESSION' session yet — create one with:  prefix + A"
  read -rp "Press enter to close…"
  exit 0
fi

selected="$(tmux list-windows -t "$SESSION" \
  -F '#{session_name}:#{window_index} │ #{window_name} │ #{pane_current_path}' \
  | fzf \
      --prompt="Claude> " \
      --reverse --no-sort \
      --delimiter="│" \
      --with-nth=2,3 \
      --preview='tmux capture-pane -ep -t {1}' \
      --preview-window=down:60%)"

[[ -z "$selected" ]] && exit 0

target="$(awk -F '│' '{print $1}' <<<"$selected" | xargs)"
tmux switch-client -t "$target"
tmux select-window -t "$target"
