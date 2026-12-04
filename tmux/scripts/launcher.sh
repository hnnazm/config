#!/usr/bin/env bash

PROJECT_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/tmux/projects"
CONTAINERS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/containers"
RUNNER_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/tmux/runners"
LIST="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/launcher-list.sh"

# FZF_DEFAULT_OPTS (bash/scripts/fzf) binds ctrl-u to preview-up; this picker has no preview.
selected=$("$LIST" | fzf --popup center,80% \
  --prompt="Launch> " \
  --header-lines=1 \
  --reverse \
  --no-sort \
  --bind=ctrl-u:unix-line-discard)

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
