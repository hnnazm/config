#!/usr/bin/env bash

CONTAINERS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/containers"

echo "NAME|STATUS"

running_names=$(podman ps --format '{{.Names}}' --filter "name=^x-")

find "$CONTAINERS_DIR" -maxdepth 2 \( -name "compose.yaml" -o -name "compose.yml" \) 2>/dev/null | sort | \
while IFS= read -r f; do
  name=$(basename "$(dirname "$f")")
  if grep -qE "^x-${name}(-|$)" <<< "$running_names"; then
    echo "$name|running"
  else
    echo "$name|stopped"
  fi
done
