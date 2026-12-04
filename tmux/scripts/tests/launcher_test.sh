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
printf '%s\n' "$@" >"$FZF_ARGS"
printf '%s\n' "$FZF_OUTPUT"
FZF
chmod +x "$BIN/fzf"

cat >"$BIN/tmux" <<'TMUX'
#!/usr/bin/env bash
[[ "$*" == "display-message -p #{client_width}" && -n "$CLIENT_WIDTH" ]] || exit 1
printf '%s\n' "$CLIENT_WIDTH"
TMUX
chmod +x "$BIN/tmux"

export PATH="$BIN:$PATH"
export XDG_CONFIG_HOME="$CONFIG"
export LAUNCH_LOG
export FZF_ARGS="$TMPDIR_TEST/fzf-args"
export CLIENT_WIDTH=188

assert_popup() {
  local client_width="$1" expected="$2"
  CLIENT_WIDTH="$client_width" FZF_OUTPUT='' bash "$LAUNCHER"
  grep -Fqx -- "$expected" "$FZF_ARGS" ||
    fail "client width ${client_width:-unknown}: expected popup $expected, got $(grep -A1 -- --popup "$FZF_ARGS" | tail -1)"
}

expected="NAME TYPE STATUS
alpha project
worker runner
db container running
web container stopped"
actual="$("$LIST" | squeeze)"
[[ "$actual" == "$expected" ]] ||
  fail "list: expected"$'\n'"$expected"$'\n'"got"$'\n'"$actual"

# TYPE is 9 wide ("container") and STATUS 7 ("running"), so NAME takes 40 - 9 - 7 - 4.
[[ "$("$LIST" 40 | grep '^db ')" == "$(printf '%-20s  %-9s  %s' db container running)" ]] ||
  fail 'NAME column must widen to fill the requested width'
[[ "$("$LIST" 40 | grep '^alpha ')" == "$(printf '%-20s  %-9s  %s' alpha project '')" ]] ||
  fail 'rows without a status must keep TYPE aligned'
[[ "$("$LIST" 10)" == "$("$LIST")" ]] || fail 'a width narrower than the rows must not truncate them'

export FZF_OUTPUT=''
bash "$LAUNCHER"
grep -Fq "load:reload('$LIST' " "$FZF_ARGS" || fail 'picker must load the combined list'
[[ ! -s "$LAUNCH_LOG" ]] || fail 'cancelled picker must not launch anything'

assert_popup 188 'center,94,50%'
assert_popup 80 'center,50,50%'
assert_popup 40 'center,40,50%'
assert_popup '' 'center,50%,50%'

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
