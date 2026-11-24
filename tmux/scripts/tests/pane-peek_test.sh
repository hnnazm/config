#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
real_tmux="$(command -v tmux)"
socket="pane-peek-test-$$"

server() { "$real_tmux" -L "$socket" "$@"; }
terminal() { "$real_tmux" -L "$socket-terminal" -f /dev/null "$@"; }
cleanup() {
  server kill-server 2>/dev/null || true
  terminal kill-server 2>/dev/null || true
}
trap cleanup EXIT

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

export XDG_CONFIG_HOME="$root"
unset TMUX TMUX_PANE FZF_DEFAULT_OPTS FZF_DEFAULT_OPTS_FILE

origin=$(server -f "$root/tmux/tmux.conf" new-session -dP -F '#{pane_id}' -s origin -n editor -x 110 -y 35 'sleep 30')
source=$(server new-session -dP -F '#{pane_id}' -s source -n worker -- sh -c '
  printf "\033[31mfirst-snapshot\033[0m\n"
  tmux wait-for next-snapshot
  printf "\033[32msecond-snapshot\033[0m\n"
  tmux wait-for pinned-snapshot
  printf "\033[34mthird-snapshot\033[0m\n"
  sleep 30
')
source_size=$(server display-message -p -t "$source" '#{pane_width}x#{pane_height}')
source_label=$(server display-message -p -t "$source" '#{session_name}:#{window_index}.#{pane_index}')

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
pinned() { server list-panes -t origin:editor -f '#{&&:#{pane_floating_flag},#{!:#{pane_modal_flag}}}' -F '#{pane_id}'; }
press() { terminal send-keys -t terminal "$@"; }

open_picker() {
  local i view screen
  press C-Space P
  for ((i = 0; i < 60; i++)); do
    view=$(modal)
    if [[ -n $view ]]; then
      screen=$(server capture-pane -p -t "$view")
      [[ $screen == *'Peek>'* && $screen == *"$source_label"* ]] && return 0
    fi
    sleep 0.05
  done
  fail 'Prefix-P did not open the fzf picker with the source pane'
}

pick_worker() {
  open_picker
  press -l worker
  press "${1:-Enter}"
}

geometry() {
  server display-message -p -t "$1" '#{pane_left} #{pane_top} #{pane_right} #{pane_bottom} #{window_width} #{window_height}'
}

assert_preview_size() {
  local view=$1 x=$2 y=$3 pane_width pane_height window_width window_height
  read -r pane_width pane_height window_width window_height <<< "$(server display-message -p -t "$view" '#{pane_width} #{pane_height} #{window_width} #{window_height}')"
  # Tmux's floating dimensions include a one-cell border on each side.
  ((pane_width + 2 == window_width * x / 100 && pane_height + 2 == window_height * y / 100)) ||
    fail "expected ${x}% by ${y}% preview in a ${window_width}x${window_height} window, got ${pane_width}x${pane_height} content"
}

await_frame() {
  local text=$1 color=$2 find_view=${3:-modal} i view frame expected
  expected=$'\033['"${color}m${text}"
  for ((i = 0; i < 60; i++)); do
    view=$("$find_view")
    if [[ -n $view ]]; then
      frame=$(server capture-pane -ep -t "$view")
      [[ $frame == *"$expected"* ]] && return 0
    fi
    sleep 0.05
  done
  fail "$find_view did not show $text in SGR color $color"
}

await_closed() {
  local action=$1 find_view=${2:-modal} i
  for ((i = 0; i < 60; i++)); do
    [[ -z $("$find_view") ]] && break
    sleep 0.05
  done
  [[ -z $("$find_view") ]] || fail "$action left a $find_view pane behind"
  [[ $(server display-message -p -c "$client" '#{pane_id}') == "$origin" ]] || fail "$action did not restore focus"
}

pane_peek_refreshes_the_selected_pane_without_switching_windows() {
  pick_worker
  await_frame first-snapshot 31
  server wait-for -S next-snapshot
  await_frame second-snapshot 32
  center_geometry=$(geometry "$(modal)")
  assert_preview_size "$(modal)" 80 75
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

the_fzf_picker_opens_peeks_in_all_five_spots() {
  local key bounds left top right bottom width height
  for key in u i j k c; do
    pick_worker "M-$key"
    await_frame second-snapshot 32
    bounds=$(geometry "$(modal)")
    read -r left top right bottom width height <<< "$bounds"
    case $key in
      u) [[ $left == 1 && $top == 1 ]] || fail 'peek is not in the top left' ;;
      i) [[ $right == "$((width - 2))" && $top == 1 ]] || fail 'peek is not in the top right' ;;
      j) [[ $left == 1 && $bottom == "$((height - 2))" ]] || fail 'peek is not in the bottom left' ;;
      k) [[ $right == "$((width - 2))" && $bottom == "$((height - 2))" ]] || fail 'peek is not in the bottom right' ;;
      c) [[ $bounds == "$center_geometry" ]] || fail 'Alt+c does not match the Enter preview' ;;
    esac
    [[ $key == c ]] || assert_preview_size "$(modal)" 50 50
    press Escape
    await_closed 'Escape'
  done
}

cancelling_the_picker_closes_the_modal_cleanly_even_when_the_window_keeps_exited_panes() {
  server set-option -w -t origin:editor remain-on-exit on
  open_picker
  press C-g
  await_closed 'Cancelling fzf'
  [[ $(server show-options -wv -t origin:editor remain-on-exit) == on ]] || fail 'peek changed the window exit policy'
}

losing_the_source_closes_both_the_temporary_peek_and_the_pinned_preview() {
  pick_worker M-C
  await_frame third-snapshot 34 pinned
  await_closed 'Pinning'
  assert_preview_size "$(pinned)" 45 35
  pick_worker
  await_frame third-snapshot 34
  server kill-pane -t "$source"
  await_closed 'Losing the source'
  await_closed 'Losing the source' pinned
}

no_eligible_panes_closes_the_peek_without_opening_an_empty_picker() {
  local i
  press C-Space P
  for ((i = 0; i < 60; i++)); do
    if [[ $(server show-messages -t "$client") == *'No other panes to peek at'* && -z $(modal) ]]; then
      return 0
    fi
    sleep 0.05
  done
  fail 'peek did not report that no other panes exist'
}

pinning_keeps_the_preview_live_without_taking_focus() {
  local left top right bottom width height i
  pick_worker M-I
  await_frame second-snapshot 32 pinned
  await_closed 'Pinning'
  read -r left top right bottom width height <<< "$(geometry "$(pinned)")"
  [[ $right == "$((width - 2))" && $top == 1 ]] || fail 'pin is not in the top right'
  assert_preview_size "$(pinned)" 50 50
  press -l editor-keystrokes
  server wait-for -S pinned-snapshot
  await_frame third-snapshot 34 pinned
  for ((i = 0; i < 60; i++)); do
    [[ $(server capture-pane -p -t "$origin") == *editor-keystrokes* ]] && break
    sleep 0.05
  done
  [[ $(server capture-pane -p -t "$origin") == *editor-keystrokes* ]] || fail 'typing did not reach the original pane'
}

await_resized_quadrant() {
  local view=$1 columns=$2 rows=$3 corner=$4 i left top right bottom width height
  for ((i = 0; i < 60; i++)); do
    read -r left top right bottom width height <<< "$(geometry "$view")"
    if ((width == columns && height == rows && right - left + 3 == width / 2 &&
      bottom - top + 3 >= height / 2 && bottom - top + 3 <= height / 2 + 1)); then
      # Tmux may add one row for the pane status line when resizing a top float.
      case $corner in
        top-right) ((right == width - 2 && top == 1)) && return 0 ;;
        bottom-left) ((left == 1 && bottom == height - 2)) && return 0 ;;
      esac
    fi
    sleep 0.05
  done
  fail "$corner preview did not resize to a quadrant of ${columns}x${rows}"
}

open_corner_previews_resize_with_the_terminal_and_stay_anchored() {
  local pin view size columns rows
  pin=$(pinned)
  pick_worker M-j
  await_frame third-snapshot 34
  view=$(modal)
  for size in '141 46' '90 30' '110 35'; do
    read -r columns rows <<< "$size"
    terminal resize-window -t terminal: -x "$columns" -y "$rows"
    await_resized_quadrant "$pin" "$columns" "$((rows - 1))" top-right
    await_resized_quadrant "$view" "$columns" "$((rows - 1))" bottom-left
  done
  press Escape
  await_closed 'Closing the resized peek'
}

pinning_a_new_preview_replaces_the_old_pin() {
  local old view i left top right bottom width height
  old=$(pinned)
  pick_worker M-J
  for ((i = 0; i < 60; i++)); do
    view=$(pinned)
    [[ -n $view && $view != "$old" && $view != *$'\n'* ]] && break
    sleep 0.05
  done
  [[ -n $view && $view != "$old" && $view != *$'\n'* ]] || fail 'expected one replacement pin'
  await_frame third-snapshot 34 pinned
  await_closed 'Replacing a pin'
  read -r left top right bottom width height <<< "$(geometry "$view")"
  [[ $left == 1 && $bottom == "$((height - 2))" ]] || fail 'replacement pin is not in the bottom left'
}

the_picker_excludes_pinned_previews_from_its_source_list() {
  local pin label
  pin=$(pinned)
  label=$(server display-message -p -t "$pin" '#{session_name}:#{window_index}.#{pane_index}')
  open_picker
  [[ $(server capture-pane -p -t "$(modal)") != *"$label"* ]] || fail 'a pinned preview was offered as a source'
  press Escape
  await_closed 'Closing the peek'
  [[ $(pinned) == "$pin" ]] || fail 'closing the peek affected the pin'
}

alt_x_unpins_even_when_the_fzf_query_matches_no_pane() {
  local scratch i screen
  scratch=$(server new-pane -dP -F '#{pane_id}' -t "$origin" -T 'Pinned peek' sleep 30)
  open_picker
  press -l unmatched-pane-query
  for ((i = 0; i < 60; i++)); do
    screen=$(server capture-pane -p -t "$(modal)")
    [[ $screen == *unmatched-pane-query* && $screen != *"$source_label"* ]] && break
    sleep 0.05
  done
  [[ $screen == *unmatched-pane-query* && $screen != *"$source_label"* ]] || fail 'fzf did not filter out the sources'
  press M-x
  for ((i = 0; i < 60; i++)); do
    [[ $(pinned) == "$scratch" ]] && break
    sleep 0.05
  done
  [[ $(pinned) == "$scratch" ]] || fail 'unpin did not leave exactly the unrelated floating pane'
  [[ $(server display-message -p -c "$client" '#{pane_id}') == "$origin" ]] || fail 'unpin changed focus'
  [[ $(server display-message -p -t "$source" '#{pane_dead}') == 0 ]] || fail 'unpin stopped the source'
  server kill-pane -t "$scratch"
}

pane_peek_refreshes_the_selected_pane_without_switching_windows
typing_in_the_preview_stays_isolated_when_pane_synchronization_is_on
escape_dismisses_the_preview_and_restores_focus
the_fzf_picker_opens_peeks_in_all_five_spots
pinning_keeps_the_preview_live_without_taking_focus
open_corner_previews_resize_with_the_terminal_and_stay_anchored
pinning_a_new_preview_replaces_the_old_pin
the_picker_excludes_pinned_previews_from_its_source_list
alt_x_unpins_even_when_the_fzf_query_matches_no_pane
cancelling_the_picker_closes_the_modal_cleanly_even_when_the_window_keeps_exited_panes
losing_the_source_closes_both_the_temporary_peek_and_the_pinned_preview
no_eligible_panes_closes_the_peek_without_opening_an_empty_picker
printf 'PASS: pane peek behavior\n'
