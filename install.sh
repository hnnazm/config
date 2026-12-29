#!/usr/bin/env bash
#
# Symlink this repo into $XDG_CONFIG_HOME (default ~/.config).
# The repo is the source of truth: anything already in the way is moved to
# $CONFIG_HOME/.sync-backups/install-<timestamp>/ before being replaced.
#
# Usage: install.sh [--dry-run]
set -euo pipefail

DRY_RUN=0
case "${1:-}" in
  "") ;;
  -n | --dry-run) DRY_RUN=1 ;;
  -h | --help)
    sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'
    exit 0
    ;;
  *)
    echo "unknown argument: $1" >&2
    exit 2
    ;;
esac

DOTFILES_DIR="$(cd "$(dirname "$0")" && pwd -P)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP_DIR="$CONFIG_HOME/.sync-backups/install-$(date +%Y%m%d-%H%M%S)"

# Directories linked into $CONFIG_HOME as a whole.
DIRS=(bash containers fzf ghostty git k9s llama nvim rex starship tmux)

# Files linked individually, because their directory also holds machine-local state
# (Homebrew writes trust.json next to the Brewfile).
FILES=(homebrew/Brewfile)

# Home dotfiles: "<path under $HOME>:<path under repo>".
# Login shells (e.g. Ghostty's `bash --login`) read ~/.profile, which sources bashrc.
HOME_LINKS=(
  ".profile:bash/profile"
  ".bashrc:bash/bashrc"
  ".inputrc:bash/inputrc"
)

linked=0 relinked=0 backed_up=0 unchanged=0 skipped=0

log() { printf '%-9s %s\n' "$1" "$2"; }

run() {
  if [ "$DRY_RUN" -eq 1 ]; then return 0; fi
  "$@"
}

backup() {
  local path="$1" rel="$1"
  case "$path" in "$HOME"/*) rel="${path#"$HOME"/}" ;; esac
  rel="${rel#/}"
  run mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
  run mv "$path" "$BACKUP_DIR/$rel"
  backed_up=$((backed_up + 1))
}

# link <source> <target> [existence-check-path]
# The check path lets a dry run validate a source that only exists after linking.
link() {
  local src="$1" dst="$2" check="${3:-$1}"

  if [ ! -e "$check" ]; then
    log skip "$dst (missing source $check)"
    skipped=$((skipped + 1))
    return
  fi

  if [ -L "$dst" ]; then
    if [ "$(readlink "$dst")" = "$src" ]; then
      unchanged=$((unchanged + 1))
      return
    fi
    log relink "$dst -> $src (was $(readlink "$dst"))"
    run rm "$dst"
    relinked=$((relinked + 1))
  elif [ -e "$dst" ]; then
    log backup "$dst"
    backup "$dst" "$dst"
    log link "$dst -> $src"
    linked=$((linked + 1))
  else
    log link "$dst -> $src"
    linked=$((linked + 1))
  fi

  run mkdir -p "$(dirname "$dst")"
  run ln -sfn "$src" "$dst"
}

# A symlinked $CONFIG_HOME pointing into the repo would make every link circular.
if [ -L "$CONFIG_HOME" ]; then
  echo "error: $CONFIG_HOME is a symlink ($(readlink "$CONFIG_HOME")); make it a real directory first" >&2
  exit 1
fi
run mkdir -p "$CONFIG_HOME"

# Submodules first, so linked directories are complete. Failures are fatal.
if [ -f "$DOTFILES_DIR/.gitmodules" ]; then
  log submodule "init --recursive"
  if [ "$DRY_RUN" -eq 0 ]; then
    git -C "$DOTFILES_DIR" submodule update --init --recursive
  fi
fi

for name in "${DIRS[@]}"; do
  link "$DOTFILES_DIR/$name" "$CONFIG_HOME/$name"
done

for file in "${FILES[@]}"; do
  link "$DOTFILES_DIR/$file" "$CONFIG_HOME/$file"
done

for entry in "${HOME_LINKS[@]}"; do
  link "$CONFIG_HOME/${entry#*:}" "$HOME/${entry%%:*}" "$DOTFILES_DIR/${entry#*:}"
done

# ~/.bash_profile takes precedence over ~/.profile in login shells.
if [ -e "$HOME/.bash_profile" ] && [ ! -L "$HOME/.bash_profile" ]; then
  log warn "~/.bash_profile exists and shadows ~/.profile; login shells won't load bash/profile"
fi

echo
echo "linked=$linked relinked=$relinked backed_up=$backed_up unchanged=$unchanged skipped=$skipped"
if [ "$backed_up" -gt 0 ]; then echo "backups: $BACKUP_DIR"; fi
if [ "$DRY_RUN" -eq 1 ]; then echo "(dry run, nothing changed)"; fi
