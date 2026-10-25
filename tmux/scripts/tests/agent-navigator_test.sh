#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
SCRIPT="$ROOT/tmux/scripts/agent-navigator.sh"
REAL_TMUX="$(command -v tmux)"
TMPDIR_TEST="$(mktemp -d)"
SOCKET="agent-navigator-test-$$"

cleanup() {
  "$REAL_TMUX" -L "$SOCKET" kill-server 2>/dev/null || true
  rm -rf "$TMPDIR_TEST"
}
trap cleanup EXIT

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

assert_contains() {
  local expected="$1"
  grep -Fqx -- "$expected" "$TMUX_LOG" || fail "expected tmux call: $expected"
}

assert_not_in_picker() {
  local unexpected="$1"
  ! grep -Fq -- "$unexpected" "$FZF_INPUT" || fail "unexpected picker entry: $unexpected"
}

BIN="$TMPDIR_TEST/bin"
TMUX_LOG="$TMPDIR_TEST/tmux.log"
mkdir -p "$BIN"
: >"$TMUX_LOG"

cat >"$BIN/tmux" <<'TMUX'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >>"$TMUX_LOG"
case "$1" in
  list-panes)
    if [[ -n "${TMUX_PANES:-}" ]]; then
      cat "$TMUX_PANES"
    else
      if [[ "$*" == *$'\t'* ]]; then
        printf 'work\t1\t_agent\t0\t0\tclaude\t/work\n'
        printf 'ops\t2\t_agent\t1\t0\tpi\t/ops\n'
        printf 'work\t3\tproject\t0\t0\tnvim\t/work\n'
        printf 'work\t1\t_agent\t1\t1\tagent-navigator\t/work\n'
      else
        printf 'work\\t1\\t_agent\\t0\\t0\\tclaude\\t/work\n'
        printf 'ops\\t2\\t_agent\\t1\\t0\\tpi\\t/ops\n'
        printf 'work\\t3\\tproject\\t0\\t0\\tnvim\\t/work\n'
        printf 'work\\t1\\t_agent\\t1\\t1\\tagent-navigator\\t/work\n'
      fi
    fi
    ;;
esac
TMUX
chmod +x "$BIN/tmux"

cat >"$BIN/fzf" <<'FZF'
#!/usr/bin/env bash
set -euo pipefail
touch "$FZF_CALLED"
cat >"$FZF_INPUT"
printf '%s\n' "$FZF_OUTPUT"
FZF
chmod +x "$BIN/fzf"

export PATH="$BIN:$PATH"
export TMUX_LOG
export FZF_INPUT="$TMPDIR_TEST/fzf-input"
export FZF_CALLED="$TMPDIR_TEST/fzf-called"
export FZF_OUTPUT=$'ops:2.1\tops\t2\t_agent\tpi\t/ops'

bash "$SCRIPT"

assert_contains 'switch-client -t ops:2'
assert_contains 'select-pane -t ops:2.1'
assert_not_in_picker 'work:3.0'
assert_not_in_picker 'work:1.1'

: >"$TMPDIR_TEST/no-agents"
export TMUX_PANES="$TMPDIR_TEST/no-agents"
export FZF_OUTPUT=''
: >"$TMUX_LOG"
rm -f "$FZF_CALLED"
bash "$SCRIPT"
[[ ! -e "$FZF_CALLED" ]] || fail 'fzf should not run without agent panes'
assert_contains 'display-message No agent panes found'

printf 'work\t1\t_agent\t0\t0\tclaude\t/work\n' >"$TMPDIR_TEST/one-agent"
export TMUX_PANES="$TMPDIR_TEST/one-agent"
: >"$TMUX_LOG"
rm -f "$FZF_CALLED"
bash "$SCRIPT"
[[ -e "$FZF_CALLED" ]] || fail 'fzf should run when an agent pane exists'
! grep -Eq '^(switch-client|select-pane) ' "$TMUX_LOG" || fail 'cancelled picker must not switch clients'

XDG_CONFIG_HOME="$ROOT" "$REAL_TMUX" -L "$SOCKET" -f "$ROOT/tmux/tmux.conf" \
  new-session -d -s config-test 'sleep 30'
binding="$("$REAL_TMUX" -L "$SOCKET" list-keys -T prefix | grep -E '^bind-key.* A ' || true)"
[[ "$binding" == *'new-pane'* ]] || fail 'Prefix-A must create a pane'
[[ "$binding" == *'-CDO '* ]] || fail 'Prefix-A pane must be modal and dismissible'
[[ "$binding" == *'move-pane -P centre'* ]] || fail 'Prefix-A modal must be centred'
[[ "$binding" == *'agent-navigator.sh'* ]] || fail 'Prefix-A must run the agent navigator'

printf 'PASS: agent navigator behavior'
