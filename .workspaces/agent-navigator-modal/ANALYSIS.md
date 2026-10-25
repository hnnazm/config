## Context

`Prefix` + `A` opened a modal navigator but did not list the existing `_agent` pane. Expected: the existing `skills:1.1` pane in the `_agent` window is selectable. Actual: the navigator reports no agent panes.

## Investigation

| # | Mechanism hypothesis | Would be false if | Cheapest discriminating experiment | Result / eliminated space |
|---|---|---|---|---|
| 1 | `tmux list-panes -F` expands `\t` into tab separators. | Its output contains literal backslash (`0x5c`) and `t` (`0x74`) bytes rather than `0x09`. | Inspect the exact command's output with `od`. | Refuted: output uses literal `\\t`; `awk -F '\t'` receives one field, so no `_agent` row passes the filter. |

## Evidence state

- Observability: captured command output.
- Repeatability: on demand.
- Reduction: 1-minimal format separator mismatch.
- Automation: scripted predicate will be added as a regression test.
- Provenance: bounded to `694649a [tmux] add modal agent navigator`.

## Confirmed cause

- Defect: `tmux/scripts/agent-navigator.sh:8` — tmux format strings use literal `\t`, but tmux does not translate that escape into a tab.
- Chain: literal separator in format → one unseparated row reaches `awk` → `$3` is empty rather than `_agent` → every row is filtered out → picker reports no agent panes.
- Counterfactual: running the exact format and inspecting bytes shows `0x5c 0x74`, while using an actual tab delimiter yields fields that the filter can match.
- Exact shape: every pane is absent because every formatted line has only one awk field; the issue is independent of session, pane command, or modal status.

## Fix & verification

- Level: fix at the defect.
- Change: `tmux/scripts/agent-navigator.sh:7` builds the format with Bash `$'...'`, producing real tab separators before tmux receives it.
- Regression test: `tmux/scripts/tests/agent-navigator_test.sh` now models tmux emitting literal `\\t` when passed an incorrectly escaped format, and requires switching to the selected agent pane.
- Checks: `bash tmux/scripts/tests/agent-navigator_test.sh` and `bash -n tmux/scripts/agent-navigator.sh tmux/scripts/tests/agent-navigator_test.sh` pass. The real tmux format/filter command now emits `skills:1.1 2.1.304` for the existing agent pane.

## Open items

- None.
