#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
real_tmux="$(command -v tmux)"
tmp="$(mktemp -d)"
socket="pane-peek-test-$$"

server() { "$real_tmux" -L "$socket" "$@"; }
terminal() { "$real_tmux" -L "$socket-terminal" -f /dev/null "$@"; }
cleanup() {
  server kill-server 2>/dev/null || true
  terminal kill-server 2>/dev/null || true
  rm -rf -- "$tmp"
}
trap cleanup EXIT

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

# Select the fixture by pane ID regardless of list ordering or display labels.
mkdir "$tmp/bin"
cat > "$tmp/bin/fzf" <<'FZF'
#!/bin/sh
if [ "${PEEK_TEST_CANCEL:-}" = 1 ]; then
  cat >/dev/null
  touch "$PEEK_TEST_CANCELLED"
  exit 130
fi
awk -F '\t' -v id="$PEEK_TEST_TARGET" '$1 == id {print}'
FZF
chmod +x "$tmp/bin/fzf"
export PATH="$tmp/bin:$PATH" XDG_CONFIG_HOME="$root" PEEK_TEST_CANCELLED="$tmp/cancelled"
unset TMUX TMUX_PANE

origin=$(server -f "$root/tmux/tmux.conf" new-session -dP -F '#{pane_id}' -s origin -n editor -x 110 -y 35 'sleep 30')
source=$(server new-session -dP -F '#{pane_id}' -s source -n worker -- sh -c '
  printf "\033[31mfirst-snapshot\033[0m\n"
  tmux wait-for next-snapshot
  printf "\033[32msecond-snapshot\033[0m\n"
  sleep 30
')
server set-environment -t origin PEEK_TEST_TARGET "$source"
source_size=$(server display-message -p -t "$source" '#{pane_width}x#{pane_height}')

# Use a second tmux server as a PTY; native modal dismissal handles terminal keys.
terminal new-session -d -s terminal -x 110 -y 35 -- env -u TMUX \
  "$real_tmux" -L "$socket" attach-session -t origin
for ((i = 0; i < 60; i++)); do
  client=$(server list-clients -F '#{client_name}')
  [[ -n $client ]] && break
  sleep 0.05
done
[[ -n $client ]] || fail 'could not attach test client'

modal() { server list-panes -t origin:editor -f '#{pane_modal_flag}' -F '#{pane_id}'; }
press() { terminal send-keys -t terminal "$@"; }

await_frame() {
  local text=$1 color=$2 i view frame expected
  expected=$'\033['"${color}m${text}"
  for ((i = 0; i < 60; i++)); do
    view=$(modal)
    if [[ -n $view ]]; then
      frame=$(server capture-pane -ep -t "$view")
      [[ $frame == *"$expected"* ]] && return 0
    fi
    sleep 0.05
  done
  fail "modal did not show $text in SGR color $color"
}

await_closed() {
  local action=$1 i
  for ((i = 0; i < 60; i++)); do
    [[ -z $(modal) ]] && break
    sleep 0.05
  done
  [[ -z $(modal) ]] || fail "$action left a modal pane behind"
  [[ $(server display-message -p -c "$client" '#{pane_id}') == "$origin" ]] || fail "$action did not restore focus"
}

pane_peek_refreshes_the_selected_pane_without_switching_windows() {
  server list-keys -T prefix P >/dev/null 2>&1 || fail 'Prefix-P is not bound'
  press C-Space P
  await_frame first-snapshot 31
  server wait-for -S next-snapshot
  await_frame second-snapshot 32
  [[ $(server display-message -p -c "$client" '#{session_name}:#{window_name}') == 'origin:editor' ]] || fail 'peek switched the client'
  [[ $(server display-message -p -t "$source" '#{pane_width}x#{pane_height}') == "$source_size" ]] || fail 'peek resized the source'
  [[ $(server display-message -p -t "$origin" '#{pane_id}') == "$origin" ]] || fail 'origin pane was replaced'
}

typing_in_the_preview_stays_isolated_when_pane_synchronization_is_on() {
  server set-option -w -t origin:editor synchronize-panes on
  press -l preview-keystrokes
  sleep 0.25
  [[ $(server capture-pane -p -t "$origin") != *preview-keystrokes* ]] || fail 'preview keystrokes reached the underlying pane'
  [[ $(server show-options -wv -t origin:editor synchronize-panes) == on ]] || fail 'peek disabled synchronization for the window'
  server set-option -w -t origin:editor synchronize-panes off
}

escape_dismisses_the_preview_and_restores_focus() {
  press Escape
  await_closed 'Escape'
  [[ $(server display-message -p -t "$source" '#{pane_dead}') == 0 ]] || fail 'dismissal stopped the source'
}

cancelling_the_picker_closes_the_modal_cleanly_even_when_the_window_keeps_exited_panes() {
  local i
  server set-option -w -t origin:editor remain-on-exit on
  server set-environment -t origin PEEK_TEST_CANCEL 1
  press C-Space P
  for ((i = 0; i < 60; i++)); do
    [[ -e $PEEK_TEST_CANCELLED && -z $(modal) ]] && break
    sleep 0.05
  done
  [[ -e $PEEK_TEST_CANCELLED ]] || fail 'picker did not run'
  [[ -z $(modal) ]] || fail 'cancelled picker left a modal pane behind'
  [[ $(server display-message -p -c "$client" '#{pane_id}') == "$origin" ]] || fail 'cancelling did not restore focus'
  [[ $(server show-options -wv -t origin:editor remain-on-exit) == on ]] || fail 'peek changed the window exit policy'
}

losing_the_source_closes_the_preview_cleanly() {
  server set-environment -u -t origin PEEK_TEST_CANCEL
  press C-Space P
  await_frame second-snapshot 32
  server kill-pane -t "$source"
  await_closed 'Losing the source'
}

no_eligible_panes_closes_the_peek_without_opening_an_empty_picker() {
  local i
  rm -- "$PEEK_TEST_CANCELLED"
  server set-environment -t origin PEEK_TEST_CANCEL 1
  press C-Space P
  for ((i = 0; i < 60; i++)); do
    [[ ! -e $PEEK_TEST_CANCELLED ]] || fail 'fzf ran with no eligible panes'
    if [[ $(server show-messages -t "$client") == *'No other panes to peek at'* && -z $(modal) ]]; then
      return 0
    fi
    sleep 0.05
  done
  fail 'peek did not report that no other panes exist'
}

pane_peek_refreshes_the_selected_pane_without_switching_windows
typing_in_the_preview_stays_isolated_when_pane_synchronization_is_on
escape_dismisses_the_preview_and_restores_focus
cancelling_the_picker_closes_the_modal_cleanly_even_when_the_window_keeps_exited_panes
losing_the_source_closes_the_preview_cleanly
no_eligible_panes_closes_the_peek_without_opening_an_empty_picker
printf 'PASS: pane peek behavior\n'
