#!/usr/bin/env bash

PROJECT_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/tmux/projects"
CONTAINERS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/containers"
RUNNER_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/tmux/runners"
LIST="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/launcher-list.sh"

# Half the terminal, but no narrower than POPUP_MIN_WIDTH so the TYPE and STATUS
# columns are not truncated on small terminals, and no wider than the terminal.
POPUP_MIN_WIDTH=50
popup_width=50%
client_width=$(tmux display-message -p '#{client_width}' 2>/dev/null)
if [[ "$client_width" =~ ^[0-9]+$ ]]; then
  popup_width=$((client_width / 2))
  ((popup_width < POPUP_MIN_WIDTH)) && popup_width=$POPUP_MIN_WIDTH
  ((popup_width > client_width)) && popup_width=$client_width
fi

# The list is loaded from inside fzf so it can be sized to the popup. FZF_COLUMNS
# is still 0 on the start event, so fzf opens on empty input and reloads once on
# load. Each row loses 2 columns to the pointer gutter and 1 to the scrollbar.
#
# FZF_DEFAULT_OPTS (bash/scripts/fzf) binds ctrl-u to preview-up; this picker has no preview.
selected=$(fzf --popup "center,$popup_width,50%" \
  --prompt="Launch> " \
  --header-lines=1 \
  --reverse \
  --no-sort \
  --bind="load:reload('$LIST' \$((FZF_COLUMNS - 3)))+unbind(load)" \
  --bind=ctrl-u:unix-line-discard </dev/null)

[[ -z "$selected" ]] && exit 0

read -r name type _ <<<"$selected"

case "$type" in
  project)
    bash "$PROJECT_DIR/$name.sh"
    ;;
  runner)
    bash "$RUNNER_DIR/$name.sh"
    ;;
  container)
    compose_file="$CONTAINERS_DIR/$name/compose.yaml"
    [[ ! -f "$compose_file" ]] && compose_file="$CONTAINERS_DIR/$name/compose.yml"
    podman compose -f "$compose_file" up -d
    ;;
esac
