# Grafana Alloy

This stack runs [Grafana Alloy](https://grafana.com/docs/alloy/) as the local
observability agent. It sends container logs to Grafana Cloud Loki and
container-engine-host metrics to Grafana Cloud Prometheus. It follows the
repository's container conventions: it joins the external `proxy` network and
is available through Traefik at [http://alloy.localhost](http://alloy.localhost).

> On macOS, the `/proc`, `/sys`, and `/` mounts represent the Podman machine,
> not macOS. Container logs are still collected from the Podman-compatible
> socket used by the other stacks.

## Configure and start

1. In Grafana Cloud, create an access-policy token with `metrics:write` and
   `logs:write`, then copy the Prometheus and Loki connection details from the
   **Send metrics** and **Send logs** instructions.
2. Create an ignored local environment file and fill in the real values:

   ```sh
   cd containers/alloy
   cp .env.example .env.local
   $EDITOR .env.local
   ```

3. Ensure the shared Traefik network exists, then start Alloy:

   ```sh
   podman network exists proxy || podman network create proxy
   podman compose --env-file .env.local up -d
   ```

4. Open `http://alloy.localhost` to inspect component health and the running
   configuration. Follow its logs with `podman logs -f x-alloy`.

`config.alloy` intentionally discovers every container exposed by
`/var/run/docker.sock`. Containers need no individual labels to have their
logs collected. The agent adds `job="containers"`, `environment="local"`, and
the container name as Loki labels; avoid adding high-cardinality labels such
as container IDs.

## Validate configuration

From this directory, check the Alloy syntax without starting the service:

```sh
podman run --rm \
  -v "$PWD/config.alloy:/etc/alloy/config.alloy:ro" \
  grafana/alloy:v1.10.2 fmt --test /etc/alloy/config.alloy
```
