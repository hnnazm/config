#!/usr/bin/env bash
set -euo pipefail

trace_id="00112233445566778899aabbccddeeff"
payload="$(mktemp)"
trap 'rm -f "$payload"' EXIT

python3 - "$payload" <<'PY'
import struct
import sys
import time


def varint(value):
    output = bytearray()
    while value > 127:
        output.append((value & 127) | 128)
        value >>= 7
    output.append(value)
    return bytes(output)


def field_bytes(number, value):
    return varint(number << 3 | 2) + varint(len(value)) + value


def field_string(number, value):
    return field_bytes(number, value.encode())


def field_fixed64(number, value):
    return varint(number << 3 | 1) + struct.pack("<Q", value)


def key_value(key, value):
    any_value = field_string(1, value)
    return field_string(1, key) + field_bytes(2, any_value)


now = time.time_ns()
span = b"".join((
    field_bytes(1, bytes.fromhex("00112233445566778899aabbccddeeff")),
    field_bytes(2, bytes.fromhex("0011223344556677")),
    field_string(5, "local-observability-trace-fixture"),
    field_fixed64(7, now),
    field_fixed64(8, now + 1_000_000),
))
resource = b"".join((
    field_bytes(1, key_value("service.name", "trace-fixture")),
    field_bytes(1, key_value("service.namespace", "observability-fixture")),
))
scope_spans = field_bytes(2, span)
resource_spans = field_bytes(1, resource) + field_bytes(2, scope_spans)
request = field_bytes(1, resource_spans)

with open(sys.argv[1], "wb") as output:
    output.write(request)
PY

curl --fail --silent --show-error \
  --header 'Content-Type: application/x-protobuf' \
  --data-binary "@$payload" \
  http://127.0.0.1:4318/v1/traces >/dev/null

for attempt in $(seq 1 15); do
  if curl --fail --silent --show-error \
    "http://tempo.localhost/api/traces/$trace_id" | jq --exit-status '.batches | length > 0' >/dev/null; then
    echo "OTLP trace is queryable in Tempo."
    exit 0
  fi
  sleep 1
done

printf 'Trace %s was not found in Tempo.\n' "$trace_id" >&2
exit 1
