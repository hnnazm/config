#!/usr/bin/env bash
set -euo pipefail

alpha_name="observability-log-alpha"
beta_name="observability-log-beta"
alpha_message="local-observability-alpha-log"
beta_message="local-observability-beta-log"

cleanup() {
  podman rm --force "$alpha_name" "$beta_name" >/dev/null 2>&1 || true
}
trap cleanup EXIT

podman run --detach --rm --name "$alpha_name" --network proxy \
  --label observability.project=fixture-alpha \
  --label observability.service=api \
  busybox:1.36 sh -c "while true; do echo $alpha_message; sleep 1; done" >/dev/null
podman run --detach --rm --name "$beta_name" --network proxy \
  --label observability.project=fixture-beta \
  --label observability.service=worker \
  busybox:1.36 sh -c "while true; do echo $beta_message; sleep 1; done" >/dev/null

contains_log() {
  local project="$1"
  local service="$2"
  local message="$3"

  curl --fail --silent --show-error --get \
    --data-urlencode "query={project=\"$project\",service=\"$service\"}" \
    --data-urlencode 'limit=1000' \
    http://loki.localhost/loki/api/v1/query_range |
    jq --exit-status --arg message "$message" \
      '[.data.result[].values[] | .[1]] | index($message) != null' >/dev/null
}

for attempt in $(seq 1 30); do
  if contains_log fixture-alpha api "$alpha_message" &&
    contains_log fixture-beta worker "$beta_message"; then
    if ! contains_log fixture-alpha api "$beta_message"; then
      echo "Container logs are queryable by project."
      exit 0
    fi
  fi
  sleep 1
done

printf 'Project-labeled fixture logs were not isolated in Loki.\n' >&2
exit 1
