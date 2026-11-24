#!/usr/bin/env bash
set -euo pipefail

window_size_format='#{window_width}x#{window_height}'

preview_size() {
  case "$1:$2" in
    centre:pin) printf '%s\n' '45% 35%' ;;
    centre:*) printf '%s\n' '80% 75%' ;;
    *) printf '%s\n' '50% 50%' ;;
  esac
}

find_pin() {
  tmux list-panes -t "$1" -f '#{@pane-peek-pin}' -F '#{pane_id}'
}

pick_pane() {
  local origin=$1 format panes
  format=$'#{pane_id}\t#{||:#{pane_modal_flag},#{@pane-peek-pin}}\t#{session_name}:#{window_index}.#{pane_index}\t#{window_name}\t#{pane_current_command}'
  panes=$(tmux list-panes -a -F "$format" | awk -F '\t' -v origin="$origin" '$1 != origin && $2 != 1') || return
  if [[ -z $panes && -z $(find_pin "$origin") ]]; then
    tmux display-message 'No other panes to peek at'
    return 1
  fi
  printf '%s' "$panes" | fzf --no-multi --no-print-query --reverse --prompt='Peek> ' --delimiter=$'\t' --with-nth=3.. \
    --no-expect --expect=alt-u,alt-i,alt-j,alt-k,alt-c,alt-U,alt-I,alt-J,alt-K,alt-C,alt-x \
    --header=$'Enter: center | Alt+u/i/j/k: top left/right, bottom left/right\nAlt+Shift+u/i/j/k/c: pin | Alt+x: unpin'
}

render_pane() {
  local target=$1 position=$2 kind=$3 last_size=$4 frame width height metrics size rows
  read -r width height <<< "$(preview_size "$position" "$kind")"
  # Clip wide lines rather than letting them wrap and push other rows offscreen.
  printf '\033[?7l\033[?25l'
  while :; do
    frame=$(tmux capture-pane -ep -t "$target" 2>/dev/null) || return 0
    metrics=$(tmux display-message -p -t "$TMUX_PANE" "$window_size_format #{pane_height}") || return 0
    read -r size rows <<< "$metrics"
    if [[ $size != "$last_size" ]]; then
      if tmux resize-pane -t "$TMUX_PANE" -x "$width" -y "$height" \; \
        move-pane -t "$TMUX_PANE" -P "$position" 2>/dev/null; then
        rows=$(tmux display-message -p -t "$TMUX_PANE" '#{pane_height}') || return 0
      fi
      last_size=$size
    fi
    frame=$(printf '%s\n' "$frame" | tail -n "$rows")
    printf '\033[0m\033[H\033[2J%s\033[0m' "$frame"
    sleep 0.5
  done
}

pin_pane() {
  local origin=$1 position=$2 target=$3 pane width height window_size
  read -r width height <<< "$(preview_size "$position" pin)"
  window_size=$(tmux display-message -p -t "$origin" "$window_size_format") || return
  pane=$(tmux new-pane -AdP -F '#{pane_id}' -t "$origin" -x "$width" -y "$height" -T 'Pinned peek' -- "$0" render "$target" "$position" "$window_size") || return
  tmux set-option -p -t "$pane" synchronize-panes off \; \
    set-option -p -t "$pane" remain-on-exit off \; \
    select-pane -d -t "$pane" \; \
    move-pane -t "$pane" -P "$position" \; \
    set-option -p -t "$pane" @pane-peek-pin 1 \; \
    kill-pane -a -t "$pane" -f '#{@pane-peek-pin}'
}

case $1 in
  open)
    read -r width height <<< "$(preview_size centre peek)"
    window_size=$(tmux display-message -p -t "$2" "$window_size_format")
    # The new pane is the target of both overrides; leave the window's options intact.
    exec tmux new-pane -OCD -t "$2" -x "$width" -y "$height" -T 'Pane peek' -- "$0" view "$2" "$window_size" \; \
      set-option -p synchronize-panes off \; \
      set-option -p remain-on-exit off \; \
      move-pane -P centre
    ;;
  view)
    # fzf still reports the unpin key when it exits with no match.
    answer=$(pick_pane "$2") || [[ $answer == alt-x ]] || exit 0
    key=${answer%%$'\n'*}
    case $key in
      alt-u|alt-U) position=top-left ;;
      alt-i|alt-I) position=top-right ;;
      alt-j|alt-J) position=bottom-left ;;
      alt-k|alt-K) position=bottom-right ;;
      ''|alt-c|alt-C) position=centre ;;
      alt-x)
        pane=$(find_pin "$2")
        [[ -z $pane ]] || exec tmux kill-pane -t "$pane"
        exit 0
        ;;
      *) exit 0 ;;
    esac
    selected=${answer#*$'\n'}
    target=${selected%%$'\t'*}
    [[ $target =~ ^%[0-9]+$ ]] || exit 0
    if [[ $key == alt-[UIJKC] ]]; then
      pin_pane "$2" "$position" "$target"
    else
      window_size=$3
      # A corner preview reuses the centered picker, so apply its geometry on the first frame.
      [[ $position == centre ]] || window_size=
      render_pane "$target" "$position" peek "$window_size"
    fi
    ;;
  render)
    render_pane "$2" "$3" pin "$4"
    ;;
esac
