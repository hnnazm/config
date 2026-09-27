#!/usr/bin/env bash
set -euo pipefail

now="$(python3 -c 'import time; print(time.time_ns())')"
start="$(python3 -c 'import time; print(time.time_ns() - 1_000_000_000)')"
payload="$(mktemp)"
trap 'rm -f "$payload"' EXIT

cat >"$payload" <<EOF
{
  "resourceMetrics": [{
    "resource": {
      "attributes": [
        {"key": "service.name", "value": {"stringValue": "metric-fixture"}},
        {"key": "service.namespace", "value": {"stringValue": "observability-fixture"}}
      ]
    },
    "scopeMetrics": [{
      "metrics": [{
        "name": "local_observability_fixture_gauge",
        "gauge": {
          "dataPoints": [{"asDouble": 42, "startTimeUnixNano": "$start", "timeUnixNano": "$now"}]
        }
      }]
    }]
  }]
}
EOF

curl --fail --silent --show-error \
  --header 'Content-Type: application/json' \
  --data-binary "@$payload" \
  http://127.0.0.1:4318/v1/metrics >/dev/null

for attempt in $(seq 1 15); do
  result="$(curl --fail --silent --show-error --get \
    --data-urlencode 'query=local_observability_fixture_gauge' \
    http://prometheus.localhost/api/v1/query)"
  if jq --exit-status '
    .data.result | any(
      .metric.job == "observability-fixture/metric-fixture" and
      .value[1] == "42"
    )
  ' <<<"$result" >/dev/null; then
    echo "OTLP metrics are queryable in Prometheus."
    exit 0
  fi
  sleep 1
done

printf 'OTLP metric fixture was not found in Prometheus.\n' >&2
exit 1
