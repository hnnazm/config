#!/usr/bin/env bash
# Prints the prefix-R launcher entries as NAME TYPE STATUS columns.
# With a WIDTH argument, the NAME column widens so each row spans WIDTH columns.

CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
width="${1:-0}"

shopt -s nullglob

rows=("NAME|TYPE|STATUS")

for f in "$CONFIG"/tmux/projects/*.sh; do
  name="${f##*/}"
  rows+=("${name%.sh}|project|")
done

for f in "$CONFIG"/tmux/runners/*.sh; do
  name="${f##*/}"
  rows+=("${name%.sh}|runner|")
done

running_names=$(podman ps --format '{{.Names}}' --filter "name=^x-" 2>/dev/null)
for f in "$CONFIG"/containers/*/compose.y*ml; do
  dir="${f%/*}"
  name="${dir##*/}"
  if grep -qE "^x-${name}(-|$)" <<<"$running_names"; then
    rows+=("$name|container|running")
  else
    rows+=("$name|container|stopped")
  fi
done

name_w=0 type_w=0 status_w=0
for row in "${rows[@]}"; do
  IFS='|' read -r name type status <<<"$row"
  ((${#name} > name_w)) && name_w=${#name}
  ((${#type} > type_w)) && type_w=${#type}
  ((${#status} > status_w)) && status_w=${#status}
done

# Columns are separated by two spaces.
((width - type_w - status_w - 4 > name_w)) && name_w=$((width - type_w - status_w - 4))

for row in "${rows[@]}"; do
  IFS='|' read -r name type status <<<"$row"
  printf '%-*s  %-*s  %s\n' "$name_w" "$name" "$type_w" "$type" "$status"
done
