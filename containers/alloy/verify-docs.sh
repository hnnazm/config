#!/usr/bin/env bash
set -euo pipefail

! grep -qiE 'grafana cloud|GRAFANA_CLOUD|metrics:write|logs:write' containers/alloy/README.md
! test -e containers/alloy/.env.example
grep -q 'PODMAN_SOCKET_PATH' containers/alloy/README.md
grep -q 'service.namespace' containers/alloy/README.md
grep -q 'AgentO11y' containers/alloy/README.md
