# Local reverse proxy

Traefik routes services on the shared `proxy` network to their `.localhost`
hostnames on HTTP port 80.

## Rootless Podman on macOS

The Podman VM normally reserves ports below 1024 for privileged processes.
Install this persistent VM setting once so rootless Podman can publish port 80.
From the repository root:

```sh
podman machine ssh 'sudo tee /etc/sysctl.d/90-traefik-rootless-ports.conf >/dev/null' \
  < containers/traefik/90-traefik-rootless-ports.conf
podman machine ssh 'sudo sysctl -p /etc/sysctl.d/90-traefik-rootless-ports.conf'

podman network exists proxy || podman network create proxy
podman compose -f containers/traefik/compose.yaml up -d
```

The setting survives VM reboots, but must be reinstalled if the VM is deleted
and recreated. It permits **all unprivileged processes inside the VM** to bind
ports 80–1023, not just Traefik. Container `NET_BIND_SERVICE` capabilities alone
do not grant this permission to Podman's host-port helper.

Verify:

```sh
podman machine ssh 'sysctl net.ipv4.ip_unprivileged_port_start'
podman ps --filter name=x-traefik
curl --fail --resolve traefik.localhost:80:127.0.0.1 http://traefik.localhost/dashboard/
```

The dashboard is available at http://traefik.localhost/dashboard/.

Compose disables SELinux container labeling for Traefik to access the existing
Podman API socket, matching `traefik.container`. It does not relabel the shared
socket or disable SELinux globally. Treat Traefik as trusted: the API socket
provides control over the user's containers even when mounted read-only.
Port 80 is published on all interfaces; this unauthenticated local setup should
only be used on a trusted machine/network.
