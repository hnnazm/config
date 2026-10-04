# Local observability stack

This unified stack runs Grafana, Prometheus, Loki, Tempo, and Alloy locally. Persistent data is stored under `${XDG_DATA_HOME:-$HOME/.local/share}/containers/observability`.

## Start

```sh
cd containers/observability
podman compose up -d
bash verify-backends.sh
bash alloy/verify-metrics.sh
bash alloy/verify-traces.sh
bash alloy/verify-project-logs.sh
```

Grafana is at http://grafana.localhost. Prometheus, Loki, Tempo, and Alloy use their matching `.localhost` hostnames.

## Integrate containers

Alloy automatically discovers logs from every running container. Add durable labels in each project Compose service to separate them:

```yaml
labels:
  observability.project: my-project
  observability.service: api
```

For OTLP applications, use `service.namespace` as the project and `service.name` as the service. Containers export to `http://alloy:4318`; native host applications export to `http://127.0.0.1:4318` with `OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf`.

If the rootless Podman socket is not `/run/user/501/podman/podman.sock`, set this before starting:

```sh
export PODMAN_SOCKET_PATH="$(podman info --format '{{.Host.RemoteSocket.Path}}' | sed 's#^unix://##')"
```

The current native AgentO11y process must use Alloy's host OTLP endpoint. A future AgentO11y container only needs to join `proxy` and add the labels above for automatic log collection.
