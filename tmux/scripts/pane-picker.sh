#!/usr/bin/env bash
# Pane picker: default is current session, ctrl-a for all, ctrl-c for claude

FMT="#{session_name}:#{window_index}.#{pane_index}|#{window_name}|#{pane_current_command}|#{pane_current_path}"
HDR="TARGET|WINDOW|CMD|PATH"

SESSION="(echo '$HDR'; tmux list-panes -s -F '$FMT') | column -t -s'|'"
ALL="(echo '$HDR'; tmux list-panes -a -F '$FMT') | column -t -s'|'"
CLAUDE="(echo '$HDR'; tmux list-panes -s -t claude -F '$FMT') | column -t -s'|'"

selected=$(eval "$SESSION" 2>/dev/null | fzf \
  --prompt="Session> " \
  --header="ctrl-s: session  │  ctrl-a: all  │  ctrl-c: claude" \
  --header-lines=1 \
  --reverse \
  --no-sort \
  --preview='tmux capture-pane -ep -t {1}' \
  --preview-window=down:60% \
  --bind="ctrl-a:change-prompt(All> )+reload($ALL)" \
  --bind="ctrl-c:change-prompt(Claude> )+reload($CLAUDE)" \
  --bind="ctrl-s:change-prompt(Session> )+reload($SESSION)")

[[ -z "$selected" ]] && exit 0

target=$(echo "$selected" | awk '{print $1}')
tmux switch-client -t "$target"
