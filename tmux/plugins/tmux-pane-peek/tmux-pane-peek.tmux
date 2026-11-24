#!/usr/bin/env bash
set -euo pipefail

plugin_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tmux set-option -gq @pane-peek-script "$plugin_dir/peek.sh"
tmux bind-key -N 'Peek at or pin another pane' P run-shell -b 'exec #{q:@pane-peek-script} open #{pane_id}'

# Drop the old position menu on reload without removing a user-defined binding.
if [[ $(tmux list-keys -N -T prefix O 2>/dev/null || true) == *'Choose a pane peek position' ]]; then
  tmux unbind-key O
fi
