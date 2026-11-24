#!/usr/bin/env bash

SESSION="llama-router"

if tmux has-session -t "=$SESSION" 2>/dev/null; then
  tmux display-message "llama_router already running"
  exit 0
fi

tmux new-session -d -s "$SESSION" -n "router" -c "$HOME"
tmux send-keys -t "$SESSION" "llama_router" Enter
tmux display-message "llama_router started in background (session: $SESSION)"
