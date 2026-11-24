#!/usr/bin/env bash

# The 45×5 floating pane in tmux.conf has a 43×3 interior.
printf '\033[2;14H• Display Awake •'
exec caffeinate -d
