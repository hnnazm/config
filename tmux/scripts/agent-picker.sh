#!/usr/bin/env bash
# shellcheck source=/dev/null
source "${XDG_CONFIG_HOME:-$HOME/.config}/bash/scripts/fzf" 2>/dev/null
# Popup picker for which coding agent to launch into the CURRENT session.
#   enter  -> reuse the session's "_agent" window if one exists (new pane),
#             else create it
#   ctrl-o -> always open in a brand new "_agent" window
# Optional arg $1 = dir for the new pane/window.
set -uo pipefail

DIR="${1:-$PWD}"
NEW="${XDG_CONFIG_HOME:-$HOME/.config}/tmux/scripts/agent-new.sh"

out="$(printf 'claude code\npi\nopencode\n' | fzf --popup center,40% \
  --prompt="Agent> " \
  --header="enter: launch (pane if _agent exists)  │  ctrl-o: new window" \
  --reverse --no-sort \
  --expect=ctrl-o)"

key="$(head -1 <<<"$out")"
choice="$(tail -n +2 <<<"$out")"

[[ -z "$choice" ]] && exit 0

case "$choice" in
  "claude code") agent="claude" ;;
  "pi") agent="pi" ;;
  "opencode") agent="opencode" ;;
  *) exit 0 ;;
esac

if [[ "$key" == "ctrl-o" ]]; then
  exec "$NEW" "$agent" "$DIR" window
fi

exec "$NEW" "$agent" "$DIR"
