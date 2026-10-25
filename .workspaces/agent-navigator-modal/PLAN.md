# Agent Navigator Modal Plan

## Context

- Mode: brownfield.
- Scope: add a cross-session tmux 3.8 modal navigator for panes in `_agent` windows.
- Baseline: `bash -n tmux/scripts/agent-picker.sh tmux/scripts/agent-new.sh` passed. No existing tmux test harness exists.
- Runtime: tmux 3.8 and fzf 0.74.5.
- Existing uncommitted work: `tmux/tmux.conf` has unrelated user changes; `tmux/scripts/claude-new.sh` and `tmux/scripts/claude-picker.sh` are already deleted. Do not overwrite or stage them.

## Phase 1: Cross-session modal agent navigator

### Behavior

`Prefix` + `A` opens a native modal pane that lists non-modal panes in `_agent` windows across all sessions, previews the selected pane, and switches the current client to the selected session/window/pane. It reports no eligible panes and makes no switch on cancellation.

### Scope

- Add `tmux/scripts/agent-navigator.sh`.
- Add a mocked shell test at `tmux/scripts/tests/agent-navigator_test.sh`.
- Bind `Prefix` + `A` to a tmux 3.8 modal `new-pane -O` with click-outside and Escape/Ctrl-c dismissal.

### Out of scope

- Agent creation and existing `agent-picker.sh`/`agent-new.sh` behavior.
- New dependencies, fzf replacement, or theme/keybinding refactors outside the isolated navigator binding.

### TDD slices

1. The selected agent pane switches the client to its exact session/window/pane.
2. Non-agent and modal panes are excluded from the picker.
3. Empty results display a message, and cancellation makes no switch.

### Design

`agent-navigator.sh` is the cohesive boundary for cross-session agent discovery and navigation. Agent creation remains owned by `agent-new.sh`.

### Verification

```sh
bash tmux/scripts/tests/agent-navigator_test.sh
bash -n tmux/scripts/agent-navigator.sh
```

Manual: with agent panes in `_agent` windows in two sessions, `Prefix` + `A` lists only those panes, previews the selected pane, and switches to it; Escape closes the modal without switching.

### Commit boundary

One atomic commit after phase acceptance, containing the navigator, test, isolated config binding hunk, and this plan.

## Phase outcomes

### Phase 1: Cross-session modal agent navigator — accepted under unattended approval

- Added a modal `Prefix` + `A` navigator for non-modal panes in `_agent` windows across all sessions.
- Added mocked behavior tests for exact target switching, modal/non-agent filtering, empty results, and cancellation.
- Verification passed:
  - `bash tmux/scripts/tests/agent-navigator_test.sh`
  - `bash -n tmux/scripts/agent-navigator.sh tmux/scripts/tests/agent-navigator_test.sh`
  - `tmux source-file "$HOME/.config/tmux/tmux.conf"` followed by `tmux list-keys -T prefix | grep -F agent-navigator`
- `shellcheck` is not installed, so it was not run.
- Implementation commit: `694649a [tmux] add modal agent navigator`.
- Plan record commit: pending.
