#!/usr/bin/env bash
# shellcheck source=/dev/null
source "${XDG_CONFIG_HOME:-$HOME/.config}/bash/scripts/alias" 2>/dev/null
source "${XDG_CONFIG_HOME:-$HOME/.config}/bash/scripts/fzf" 2>/dev/null

PROJECT_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/tmux/projects"
CONTAINERS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/containers"

PROJECTS="(echo 'NAME'; ls '$PROJECT_DIR'/*.sh 2>/dev/null | xargs -I{} basename {} .sh) | column -t -s'|'"
CONTAINERS="'${XDG_CONFIG_HOME:-$HOME/.config}/tmux/scripts/container-list.sh' | column -t -s'|'"

selected=$(eval "$PROJECTS" 2>/dev/null | fzf --popup center,80% \
  --prompt="Project> " \
  --header="ctrl-u: containers  │  ctrl-p: projects" \
  --header-lines=1 \
  --reverse \
  --no-sort \
  --preview='
    name=$(echo {} | awk "{print \$1}")
    status=$(echo {} | awk "{print \$2}")
    if [[ "$status" == "running" || "$status" == "stopped" ]]; then
      f="'"$CONTAINERS_DIR"'/$name/compose.yaml"
      [[ ! -f "$f" ]] && f="'"$CONTAINERS_DIR"'/$name/compose.yml"
      cat "$f"
    else
      cat "'"$PROJECT_DIR"'/$name.sh"
    fi
  ' \
  --preview-window=down:60% \
  --bind="ctrl-u:change-prompt(Container> )+reload($CONTAINERS)" \
  --bind="ctrl-p:change-prompt(Project> )+reload($PROJECTS)")

[[ -z "$selected" ]] && exit 0

name=$(echo "$selected" | awk '{print $1}')
status=$(echo "$selected" | awk '{print $2}')

if [[ "$status" == "running" || "$status" == "stopped" ]]; then
  compose_file="$CONTAINERS_DIR/$name/compose.yaml"
  [[ ! -f "$compose_file" ]] && compose_file="$CONTAINERS_DIR/$name/compose.yml"
  podman compose -f "$compose_file" up -d
else
  bash "$PROJECT_DIR/$name.sh"
fi
