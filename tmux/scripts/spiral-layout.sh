#!/usr/bin/env bash
# Arrange a window's tiled panes in the spiral that repeated prefix-Enter splits
# build: in pane index order, each pane keeps the first half of the space left,
# split along its longer side, and the rest goes to the right or below.
# Floating panes are not part of the layout and stay where they are.
# $1 = target window.
set -uo pipefail

window="${1:?usage: spiral-layout.sh target-window}"

read -r width height cell_width cell_height border_status < <(tmux display-message -p -t "$window" \
  '#{window_width} #{window_height} #{window_cell_width} #{window_cell_height} #{pane-border-status}')
count=$(tmux list-panes -t "$window" -f '#{!:#{pane_floating_flag}}' -F x | wc -l)
count=$((count))

# Prints the layout cells for panes i onward, filling the w x h region at x,y.
# dir is the direction of the enclosing container; a split in the same direction
# continues its list instead of nesting, as split-window does.
cells() {
  local x=$1 y=$2 w=$3 h=$4 i=$5 dir=$6 pane_h first rest split

  if ((i == count - 1)); then
    printf '%dx%d,%d,%d,%d' "$w" "$h" "$x" "$y" "$i"
    return
  fi

  # Decide as prefix-Enter does, from the pane's size: a border status line
  # takes a row from the panes along the window edge it sits on.
  pane_h=$h
  [[ $border_status == top ]] && ((y == 0)) && ((pane_h--))
  [[ $border_status == bottom ]] && ((y + h == height)) && ((pane_h--))

  if ((w * cell_width > pane_h * cell_height)); then
    first=$((w - 1 - (w - 1) / 2))
    rest=$((w - 1 - first))
    ((rest > 0)) || return 1
    split="${first}x$h,$x,$y,$i,$(cells $((x + first + 1)) "$y" "$rest" "$h" $((i + 1)) h)" || return 1
    if [[ $dir == h ]]; then
      printf '%s' "$split"
    else
      printf '%dx%d,%d,%d{%s}' "$w" "$h" "$x" "$y" "$split"
    fi
  else
    first=$((h - 1 - (h - 1) / 2))
    rest=$((h - 1 - first))
    ((rest > 0)) || return 1
    split="${w}x$first,$x,$y,$i,$(cells "$x" $((y + first + 1)) "$w" "$rest" $((i + 1)) v)" || return 1
    if [[ $dir == v ]]; then
      printf '%s' "$split"
    else
      printf '%dx%d,%d,%d[%s]' "$w" "$h" "$x" "$y" "$split"
    fi
  fi
}

# tmux rejects a layout unless it starts with this 16-bit checksum of the rest.
checksum() {
  local layout=$1 sum=0 i char
  for ((i = 0; i < ${#layout}; i++)); do
    printf -v char '%d' "'${layout:i:1}"
    sum=$((((sum >> 1) + ((sum & 1) << 15) + char) & 0xffff))
  done
  printf '%04x' "$sum"
}

if ! layout=$(cells 0 0 "$width" "$height" 0 none); then
  tmux display-message "Too many panes for a spiral in this window"
  exit 0
fi

if ! error=$(tmux select-layout -t "$window" "$(checksum "$layout"),$layout" 2>&1); then
  tmux display-message "spiral layout: $error"
fi
