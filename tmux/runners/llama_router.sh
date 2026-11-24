#!/usr/bin/env bash

SESSION="llama-router"

if tmux has-session -t "=$SESSION" 2>/dev/null; then
  tmux display-message "llama_router already running"
  exit 0
fi

tmux new-session -d -s "$SESSION" -n "router" -c "$HOME" \
  bash -lc 'llama_router' || exit 1
tmux display-message "llama_router started in background (session: $SESSION)"
