#!/usr/bin/env bash
# Launch a new agent in the CURRENT session, in dir $2.
# $1 = agent binary to launch (e.g. "claude", "pi").
# $2 = dir (default $PWD).
# $3 = mode: "auto" (default) reuses the session's existing "_agent" window
#      if one exists - splitting a new pane into it - else creates it;
#      "window" always opens a brand new "_agent" window instead.
set -uo pipefail

AGENT="${1:?agent name required}"
DIR="${2:-$PWD}"
MODE="${3:-auto}"

if ! command -v "$AGENT" >/dev/null 2>&1; then
  tmux display-message "agent-new: '$AGENT' is not installed / not on \$PATH"
  exit 1
fi

# Launch the agent as the pane's command through a login shell (derived from
# the configured default-command) instead of send-keys. send-keys races the
# new pane's shell startup and can drop/prepend characters. Running it as the
# command also means the pane closes when the agent exits.
LOGIN_SHELL="$(tmux show-options -gv default-command 2>/dev/null)"
[[ -z "$LOGIN_SHELL" ]] && LOGIN_SHELL="$(tmux show-options -gv default-shell 2>/dev/null) -l"
LAUNCH="$LOGIN_SHELL -c 'exec $AGENT'"

SESSION="$(tmux display-message -p '#{session_name}')"

new_window() {
  # -b inserts before the target window instead of failing with "index in
  # use", shifting existing windows up so this one always lands at the base
  # index.
  local base_index
  base_index="$(tmux show-options -gv base-index 2>/dev/null)"
  [[ -z "$base_index" ]] && base_index=0
  tmux new-window -b -P -F '#{session_name}:#{window_index}' \
    -n "_agent" -t "$SESSION:$base_index" -c "$DIR" "$LAUNCH"
}

if [[ "$MODE" == "window" ]]; then
  target="$(new_window)"
else
  existing="$(tmux list-windows -t "$SESSION" -F '#{window_index} #{window_name}' \
    | awk '$2 == "_agent" {print $1; exit}')"
  if [[ -n "$existing" ]]; then
    target="$(tmux split-window -P -F '#{session_name}:#{window_index}' \
      -t "$SESSION:$existing" -c "$DIR" "$LAUNCH")"
  else
    target="$(new_window)"
  fi
fi

tmux switch-client -t "$target"
