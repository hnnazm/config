# Local observability backends

This stack runs Grafana, Prometheus, Loki, and Tempo locally. Persistent data is stored below `${XDG_DATA_HOME:-$HOME/.local/share}/containers/observability`.

```sh
cd containers/observability
podman compose up -d
bash verify-backends.sh
```

Open Grafana at `http://grafana.localhost` (`admin` / `admin`). Prometheus, Loki, and Tempo are available at their matching `.localhost` hostnames.

Start `../alloy` to collect telemetry.
