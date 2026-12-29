#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
real_tmux="$(command -v tmux)"
socket="spiral-layout-test-$$"

server() { "$real_tmux" -L "$socket" "$@"; }
terminal() { "$real_tmux" -L "$socket-terminal" -f /dev/null "$@"; }
cleanup() {
  server kill-server 2>/dev/null || true
  terminal kill-server 2>/dev/null || true
}
trap cleanup EXIT

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

export XDG_CONFIG_HOME="$root"
unset TMUX TMUX_PANE

server -f "$root/tmux/tmux.conf" new-session -d -s spiral -x 188 -y 52

# Use a second tmux server as a PTY so the prefix bindings run as typed keys.
terminal new-session -d -s terminal -x 188 -y 52 -- env -u TMUX \
  "$real_tmux" -L "$socket" attach-session -t spiral
for ((i = 0; i < 60; i++)); do
  client=$(server list-clients -F '#{client_name}')
  [[ -n $client ]] && break
  sleep 0.05
done
[[ -n $client ]] || fail 'could not attach test client'

press() { terminal send-keys -t terminal "$@"; }

# The layout without pane IDs and focus, so windows built separately compare equal.
shape() {
  server display-message -p -t "$1" '#{window_layout}' |
    sed -E 's/,"I":"%[0-9]+"//g; s/,"a":true//g; s/,"l":[0-9]+//g'
}

tiled_panes() { server list-panes -t "$1" -f '#{!:#{pane_floating_flag}}' -F x | wc -l | tr -d ' '; }

split_to() {
  local window=$1 panes=$2 i
  while (($(tiled_panes "$window") < panes)); do
    local before
    before=$(tiled_panes "$window")
    press C-Space Enter
    for ((i = 0; i < 60; i++)); do
      (($(tiled_panes "$window") > before)) && break
      sleep 0.05
    done
    (($(tiled_panes "$window") > before)) || fail "prefix-Enter did not split $window"
  done
}

respiral() {
  local window=$1 before i
  before=$(server display-message -p -t "$window" '#{window_layout}')
  press C-Space M-8
  for ((i = 0; i < 60; i++)); do
    [[ $(server display-message -p -t "$window" '#{window_layout}') != "$before" ]] && return 0
    sleep 0.05
  done
  fail "prefix-M-8 did not change the layout of $window"
}

# Builds a spiral with prefix-Enter, scrambles it, and expects prefix-M-8 to
# restore the same tree, sizes and active pane.
check_size() {
  local width=$1 height=$2 panes=$3 window spiral active
  terminal resize-window -t terminal -x "$width" -y "$height"
  window=$(server new-window -P -F '#{window_id}' -t spiral)
  split_to "$window" "$panes"
  spiral=$(shape "$window")
  server select-pane -t "$window.2"
  active=$(server display-message -p -t "$window" '#{pane_id}')

  server select-layout -t "$window" even-vertical
  [[ $(shape "$window") != "$spiral" ]] || fail "even-vertical did not change ${width}x$height"
  respiral "$window"
  [[ $(shape "$window") == "$spiral" ]] ||
    fail "${width}x$height with $panes panes: expected $spiral, got $(shape "$window")"
  [[ $(server display-message -p -t "$window" '#{pane_id}') == "$active" ]] ||
    fail "${width}x$height: active pane changed"
}

check_size 188 52 5
check_size 70 60 4
check_size 300 20 4
check_size 120 40 6
# The first pane is as wide as it is tall only if its border status row is counted.
check_size 100 51 3

# Zoomed windows unzoom; floating panes keep their place out of the layout.
terminal resize-window -t terminal -x 188 -y 52
window=$(server new-window -P -F '#{window_id}' -t spiral)
split_to "$window" 4
spiral=$(shape "$window")
float=$(server new-pane -P -F '#{pane_id}' -d -t "$window" -x 40 -y 10)
float_at=$(server display-message -p -t "$float" '#{pane_left} #{pane_top} #{pane_width} #{pane_height}')
server select-layout -t "$window" tiled
server resize-pane -Z -t "$window.1"
respiral "$window"
[[ $(server display-message -p -t "$window" '#{window_zoomed_flag}') == 0 ]] || fail 'window stayed zoomed'
[[ $(server display-message -p -t "$float" '#{pane_floating_flag} #{pane_left} #{pane_top} #{pane_width} #{pane_height}') == "1 $float_at" ]] ||
  fail 'floating pane moved or was tiled'
server kill-pane -t "$float"
[[ $(shape "$window") == "$spiral" ]] || fail "with a floating pane: expected $spiral, got $(shape "$window")"

# More panes than halving can fit leaves the layout alone and says so.
window=$(server new-window -P -F '#{window_id}' -t spiral)
for ((i = 1; i < 14; i++)); do
  server split-window -d -t "$window"
  server select-layout -t "$window" tiled
done
tiled=$(server display-message -p -t "$window" '#{window_layout}')
press C-Space M-8
for ((i = 0; i < 60; i++)); do
  server show-messages | grep -q 'Too many panes for a spiral' && break
  sleep 0.05
done
server show-messages | grep -q 'Too many panes for a spiral' || fail 'no message for too many panes'
[[ $(server display-message -p -t "$window" '#{window_layout}') == "$tiled" ]] || fail 'layout changed with too many panes'

echo 'spiral-layout tests passed'
