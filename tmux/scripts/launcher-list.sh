#!/usr/bin/env bash
# Prints the prefix-R launcher entries as aligned NAME TYPE STATUS columns.

CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"

shopt -s nullglob

{
  echo "NAME|TYPE|STATUS"

  for f in "$CONFIG"/tmux/projects/*.sh; do
    name="${f##*/}"
    echo "${name%.sh}|project"
  done

  for f in "$CONFIG"/tmux/runners/*.sh; do
    name="${f##*/}"
    echo "${name%.sh}|runner"
  done

  running_names=$(podman ps --format '{{.Names}}' --filter "name=^x-" 2>/dev/null)
  for f in "$CONFIG"/containers/*/compose.y*ml; do
    dir="${f%/*}"
    name="${dir##*/}"
    if grep -qE "^x-${name}(-|$)" <<<"$running_names"; then
      echo "$name|container|running"
    else
      echo "$name|container|stopped"
    fi
  done
} | column -t -s'|'
