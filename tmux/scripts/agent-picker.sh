#!/usr/bin/env bash
# shellcheck source=/dev/null
source "${XDG_CONFIG_HOME:-$HOME/.config}/bash/scripts/fzf" 2>/dev/null
# Popup picker for which coding agent to launch as a new window in the
# CURRENT session (unlike claude-new.sh/claude-picker.sh, which operate on
# the dedicated "_agent" session).
# Optional arg $1 = dir for the new window.
set -uo pipefail

DIR="${1:-$PWD}"
NEW="${XDG_CONFIG_HOME:-$HOME/.config}/tmux/scripts/agent-new.sh"

choice="$(printf 'claude code\npi\nopencode\n' | fzf --popup center,40% \
  --prompt="Agent> " \
  --header="enter: launch in new window" \
  --reverse --no-sort)"

[[ -z "$choice" ]] && exit 0

case "$choice" in
  "claude code") agent="claude" ;;
  "pi") agent="pi" ;;
  "opencode") agent="opencode" ;;
  *) exit 0 ;;
esac

exec "$NEW" "$agent" "$DIR"
