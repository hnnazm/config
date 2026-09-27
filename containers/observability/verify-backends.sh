#!/usr/bin/env bash
set -euo pipefail

require_json() {
  local url="$1"
  local filter="$2"

  curl --fail --silent --show-error "$url" | jq --exit-status "$filter" >/dev/null
}

require_json "http://grafana.localhost/api/health" '.database == "ok"'
curl --fail --silent --show-error "http://prometheus.localhost/-/ready" >/dev/null
curl --fail --silent --show-error "http://loki.localhost/ready" >/dev/null
curl --fail --silent --show-error "http://tempo.localhost/ready" >/dev/null
curl --fail --silent --show-error --user admin:admin \
  "http://grafana.localhost/api/datasources" |
  jq --exit-status 'map(.uid) | (index("prometheus") and index("loki") and index("tempo"))' >/dev/null

echo "Local observability backends are healthy."
