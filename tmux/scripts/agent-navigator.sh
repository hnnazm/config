#!/usr/bin/env bash
# shellcheck source=/dev/null
source "${XDG_CONFIG_HOME:-$HOME/.config}/bash/scripts/fzf" 2>/dev/null
# Navigate to a pane in any session's _agent window.
set -uo pipefail

format=$'#{session_name}\t#{window_index}\t#{window_name}\t#{pane_index}\t#{pane_modal_flag}\t#{pane_current_command}\t#{pane_current_path}'
agents="$(tmux list-panes -a -F "$format" \
  | awk -F '\t' '$3 == "_agent" && $5 != "1" {printf "%s:%s.%s\t%s\t%s\t%s\t%s\t%s\n", $1, $2, $4, $1, $2, $3, $6, $7}')"

if [[ -z "$agents" ]]; then
  tmux display-message "No agent panes found"
  exit 0
fi

selected="$(printf '%s\n' "$agents" | fzf \
  --prompt='Agent> ' \
  --header='enter: switch to agent' \
  --reverse --no-sort \
  --delimiter=$'\t' --with-nth=2,3,4,5,6 \
  --preview='tmux capture-pane -ep -t {1}' \
  --preview-window=down:60%)"

[[ -z "$selected" ]] && exit 0

IFS=$'\t' read -r target _ <<<"$selected"
window="${target%.*}"
tmux switch-client -t "$window"
tmux select-pane -t "$target"
