#!/usr/bin/env bash

plugin_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tmux source-file "$plugin_dir/tmux-attn.conf"
