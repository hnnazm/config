#!/usr/bin/env bash
set -euo pipefail

pick_pane() {
  local origin=$1 format panes
  format=$'#{pane_id}\t#{pane_modal_flag}\t#{session_name}:#{window_index}.#{pane_index}\t#{window_name}\t#{pane_current_command}'
  panes=$(tmux list-panes -a -F "$format" | awk -F '\t' -v origin="$origin" '$1 != origin && $2 != 1') || return
  if [[ -z $panes ]]; then
    tmux display-message 'No other panes to peek at'
    return 1
  fi
  printf '%s\n' "$panes" | fzf --no-multi --reverse --prompt='Peek> ' --delimiter=$'\t' --with-nth=3..
}

render_pane() {
  local target=$1 frame height
  # Clip wide lines rather than letting them wrap and push other rows offscreen.
  printf '\033[?7l\033[?25l'
  while :; do
    frame=$(tmux capture-pane -ep -t "$target" 2>/dev/null) || return 0
    height=$(tmux display-message -p -t "$TMUX_PANE" '#{pane_height}')
    frame=$(printf '%s\n' "$frame" | tail -n "$height")
    printf '\033[0m\033[H\033[2J%s\033[0m' "$frame"
    sleep 0.5
  done
}

case $1 in
  open)
    # The new pane is the target of both overrides; leave the window's options intact.
    exec tmux new-pane -OCD -t "$2" -x 80% -y 75% -X 10% -Y 12% -T 'Pane peek' -- "$0" view "$2" \; \
      set-option -p synchronize-panes off \; \
      set-option -p remain-on-exit off
    ;;
  view)
    selected=$(pick_pane "$2") || exit 0
    target=${selected%%$'\t'*}
    [[ $target =~ ^%[0-9]+$ ]] || exit 1
    render_pane "$target"
    ;;
esac
