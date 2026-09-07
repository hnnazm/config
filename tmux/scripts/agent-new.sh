#!/usr/bin/env bash
# Create a new window in the CURRENT session running the given agent, in dir $2.
# $1 = agent binary to launch (e.g. "claude", "pi").
# $2 = dir (default $PWD).
set -uo pipefail

AGENT="${1:?agent name required}"
DIR="${2:-$PWD}"

if ! command -v "$AGENT" >/dev/null 2>&1; then
  tmux display-message "agent-new: '$AGENT' is not installed / not on \$PATH"
  exit 1
fi

# Launch the agent as the window's command through a login shell (derived
# from the configured default-command) instead of send-keys. send-keys races
# the new pane's shell startup and can drop/prepend characters. Running it as
# the command also means the window closes when the agent exits.
LOGIN_SHELL="$(tmux show-options -gv default-command 2>/dev/null)"
[[ -z "$LOGIN_SHELL" ]] && LOGIN_SHELL="$(tmux show-options -gv default-shell 2>/dev/null) -l"
LAUNCH="$LOGIN_SHELL -c 'exec $AGENT'"

# -b inserts before the target window instead of failing with "index in use",
# shifting existing windows up so this one always lands at the base index (1).
SESSION="$(tmux display-message -p '#{session_name}')"
BASE_INDEX="$(tmux show-options -gv base-index 2>/dev/null)"
[[ -z "$BASE_INDEX" ]] && BASE_INDEX=0
window="$(tmux new-window -b -P -F '#{session_name}:#{window_index}' -n "_agent" -t "$SESSION:$BASE_INDEX" -c "$DIR" "$LAUNCH")"
tmux switch-client -t "$window"
