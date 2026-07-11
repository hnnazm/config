#!/usr/bin/env bash

CONTAINERS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/containers"

echo "NAME|STATUS"
find "$CONTAINERS_DIR" -maxdepth 2 \( -name "compose.yaml" -o -name "compose.yml" \) 2>/dev/null | sort | \
while IFS= read -r f; do
  name=$(basename "$(dirname "$f")")
  status=$(docker-compose -f "$f" ps --services --filter "status=running" 2>/dev/null | wc -l | tr -d ' ')
  [[ "$status" -gt 0 ]] && echo "$name|running" || echo "$name|stopped"
done
