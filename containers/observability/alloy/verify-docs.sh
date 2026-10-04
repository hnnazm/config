#!/usr/bin/env bash
set -euo pipefail

! grep -qiE 'grafana cloud|GRAFANA_CLOUD|metrics:write|logs:write' containers/observability/README.md
! test -e containers/alloy/.env.example
grep -q 'PODMAN_SOCKET_PATH' containers/observability/README.md
grep -q 'service.namespace' containers/observability/README.md
grep -q 'AgentO11y' containers/observability/README.md
