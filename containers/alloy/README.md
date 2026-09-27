# Grafana Alloy (local)

Alloy collects local Podman container logs and Podman-VM host metrics, accepts OTLP metrics/logs/traces, and writes them to the local observability stack.

## Start

Start `containers/observability` first, then:

```sh
cd containers/alloy
podman compose up -d
```

If your rootless Podman socket is not `/run/user/501/podman/podman.sock`, set its path before starting:

```sh
export PODMAN_SOCKET_PATH="$(podman info --format '{{.Host.RemoteSocket.Path}}' | sed 's#^unix://##')"
podman compose up -d
```

Open `http://alloy.localhost` for Alloy health.

## Application identity

Container applications must join the external `proxy` network. Label containers with stable identities:

```yaml
labels:
  observability.project: my-project
  observability.service: api
```

Alloy adds those as Loki `project` and `service` labels. Unlabeled containers are retained as `unassigned`.

For OTLP applications, use `service.namespace` as the project and `service.name` as the service. Containers export to `http://alloy:4318`; native host applications export to `http://127.0.0.1:4318` with `OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf`.

Prometheus represents this identity as `job="service.namespace/service.name"`.

## AgentO11y

The current AgentO11y process runs natively, so its stdout/stderr is not container-log-discovered. Configure its OTLP endpoint to Alloy's host endpoint above. When AgentO11y later runs as a container, join it to `proxy` and add the labels above; Alloy will collect its logs automatically.

## Validate

```sh
bash verify-metrics.sh
bash verify-traces.sh
bash verify-project-logs.sh
```
