#!/usr/bin/env bash
set -euo pipefail

plugin_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tmux set-option -gq @pane-peek-script "$plugin_dir/peek.sh"
tmux bind-key -N 'Peek at another pane' P run-shell -b 'exec #{q:@pane-peek-script} open #{pane_id}'
