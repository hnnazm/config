#!/usr/bin/env bash
# shellcheck source=/dev/null
source "${XDG_CONFIG_HOME:-$HOME/.config}/bash/scripts/alias" 2>/dev/null
source "${XDG_CONFIG_HOME:-$HOME/.config}/bash/scripts/fzf" 2>/dev/null
# Popup picker for the "claude" session.
#   enter  -> open the selected window in a popup
#   ctrl-o -> switch to the selected window (full view)
#   ctrl-t -> spawn a new claude window in a popup
# ctrl-n / ctrl-p are left to fzf for up/down navigation.
# Optional arg $1 = dir for new windows.
set -uo pipefail

SESSION="claude"
DIR="${1:-$PWD}"
NEW="${XDG_CONFIG_HOME:-$HOME/.config}/tmux/scripts/claude-new.sh"

# No session yet -> create the first claude window and show it in a popup.
if ! tmux has-session -t "=$SESSION" 2>/dev/null; then
  exec "$NEW" "$DIR" popup
fi

out="$(tmux list-windows -t "$SESSION" \
  -F '#{session_name}:#{window_index} │ #{window_name} │ #{pane_current_path}' \
  | fzf --popup center,80% \
      --prompt="Claude> " \
      --header="enter: popup  │  ctrl-o: switch  │  ctrl-t: new" \
      --reverse --no-sort \
      --expect=ctrl-o,ctrl-t \
      --delimiter="│" \
      --with-nth=2,3 \
      --preview='tmux capture-pane -ep -t {1}' \
      --preview-window=down:60%)"

key="$(head -1 <<<"$out")"
selected="$(tail -n +2 <<<"$out")"

# ctrl-t: spawn a brand new claude window in a popup.
if [[ "$key" == "ctrl-t" ]]; then
  exec "$NEW" "$DIR" popup
fi

[[ -z "$selected" ]] && exit 0

target="$(awk -F '│' '{print $1}' <<<"$selected" | xargs)"

# ctrl-o: switch the client fully to the picked window.
if [[ "$key" == "ctrl-o" ]]; then
  tmux switch-client -t "$target"
  tmux select-window -t "$target"
  exit 0
fi

# enter: make the picked window current in the session, then show it in a popup.
tmux select-window -t "$target"
tmux display-popup -E -w 90% -h 90% "tmux attach-session -t '=$SESSION'"
