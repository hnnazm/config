#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
LAUNCHER="$ROOT/tmux/scripts/launcher.sh"
LIST="$ROOT/tmux/scripts/launcher-list.sh"
TMPDIR_TEST="$(mktemp -d)"

cleanup() {
  rm -rf "$TMPDIR_TEST"
}
trap cleanup EXIT

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

# Collapses column padding so rows compare as single-space separated fields.
squeeze() {
  sed -E 's/[[:space:]]+/ /g; s/ $//'
}

CONFIG="$TMPDIR_TEST/config"
BIN="$TMPDIR_TEST/bin"
LAUNCH_LOG="$TMPDIR_TEST/launch.log"
mkdir -p "$CONFIG/tmux/projects" "$CONFIG/tmux/runners" "$BIN"
: >"$LAUNCH_LOG"

printf 'echo "project alpha" >>"%s"\n' "$LAUNCH_LOG" >"$CONFIG/tmux/projects/alpha.sh"
printf 'echo "runner worker" >>"%s"\n' "$LAUNCH_LOG" >"$CONFIG/tmux/runners/worker.sh"
: >"$CONFIG/tmux/runners/notes.txt"

# The real containers dir is a symlink into the dotfiles repo; listing must follow it.
mkdir -p "$TMPDIR_TEST/containers/db" "$TMPDIR_TEST/containers/web" "$TMPDIR_TEST/containers/empty"
: >"$TMPDIR_TEST/containers/db/compose.yaml"
: >"$TMPDIR_TEST/containers/web/compose.yml"
ln -s "$TMPDIR_TEST/containers" "$CONFIG/containers"

cat >"$BIN/podman" <<'PODMAN'
#!/usr/bin/env bash
case "$1" in
  ps) printf 'x-db-1\nx-other\n' ;;
  *) printf 'podman %s\n' "$*" >>"$LAUNCH_LOG" ;;
esac
PODMAN
chmod +x "$BIN/podman"

cat >"$BIN/fzf" <<'FZF'
#!/usr/bin/env bash
cat >"$FZF_INPUT"
printf '%s\n' "$FZF_OUTPUT"
FZF
chmod +x "$BIN/fzf"

export PATH="$BIN:$PATH"
export XDG_CONFIG_HOME="$CONFIG"
export LAUNCH_LOG
export FZF_INPUT="$TMPDIR_TEST/fzf-input"

expected="NAME TYPE STATUS
alpha project
worker runner
db container running
web container stopped"
actual="$("$LIST" | squeeze)"
[[ "$actual" == "$expected" ]] ||
  fail "list: expected"$'\n'"$expected"$'\n'"got"$'\n'"$actual"

export FZF_OUTPUT=''
bash "$LAUNCHER"
[[ "$(squeeze <"$FZF_INPUT")" == "$("$LIST" | squeeze)" ]] || fail 'picker must open on the combined list'
[[ ! -s "$LAUNCH_LOG" ]] || fail 'cancelled picker must not launch anything'

FZF_OUTPUT="$(grep -E '^alpha ' <("$LIST"))" bash "$LAUNCHER"
FZF_OUTPUT="$(grep -E '^worker ' <("$LIST"))" bash "$LAUNCHER"
FZF_OUTPUT="$(grep -E '^db ' <("$LIST"))" bash "$LAUNCHER"
FZF_OUTPUT="$(grep -E '^web ' <("$LIST"))" bash "$LAUNCHER"

expected="project alpha
runner worker
podman compose -f $CONFIG/containers/db/compose.yaml up -d
podman compose -f $CONFIG/containers/web/compose.yml up -d"
[[ "$(cat "$LAUNCH_LOG")" == "$expected" ]] ||
  fail "launches: expected"$'\n'"$expected"$'\n'"got"$'\n'"$(cat "$LAUNCH_LOG")"

printf 'PASS: launcher behavior'
