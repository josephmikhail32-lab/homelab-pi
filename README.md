# homelab-pi

Self-hosted homelab running on a Raspberry Pi 4 8GB. Ubuntu 24.04 Server, LXD container, Docker inside.

## Hardware

| | |
|---|---|
| Board | Raspberry Pi 4 Model B 8GB |
| OS | Ubuntu 24.04 LTS (arm64) |
| Storage | MicroSD (system) + USB HDD (media) |
| Network | WiFi static IP, Tailscale VPN overlay |
| Virtualization | LXD container → Docker |

## Architecture

```
Pi (Ubuntu 24.04)
└── LXD container: homelab (redacted)
    └── Docker
        ├── AdGuard Home    (host network — DNS port 53)
        ├── Portainer       :9000
        ├── CouchDB         :5984
        ├── Jellyfin        :8096
        ├── Home Assistant  :8123
        ├── Immich          :2283
        ├── OpenWebUI       :3001
        ├── Syncthing       :8384
        └── Homepage        :7575
```

LXD proxy devices forward ports from the Pi's external IP to the container. AdGuard runs with `network_mode: host` so it can bind port 53 directly.

## Services

| Service | Port | Purpose |
|---|---|---|
| [Homepage](https://gethomepage.dev) | 7575 | Dashboard — start here |
| [AdGuard Home](https://github.com/AdguardTeam/AdGuardHome) | 80 | DNS ad/tracker blocking, whole-house DNS |
| [Portainer](https://portainer.io) | 9000 | Docker management UI |
| [CouchDB](https://couchdb.apache.org) | 5984 | Obsidian LiveSync backend |
| [Jellyfin](https://jellyfin.org) | 8096 | Media server |
| [Home Assistant](https://home-assistant.io) | 8123 | Smart home automation |
| [Immich](https://immich.app) | 2283 | Self-hosted Google Photos |
| [OpenWebUI](https://github.com/open-webui/open-webui) | 3001 | AI chat (connects to local LM Studio) |
| [Syncthing](https://syncthing.net) | 8384 | Peer-to-peer file sync |

## Quick Start

### 1. Flash Ubuntu to SD card

Use Raspberry Pi Imager. Set hostname `redacted-hostname`, enable SSH, configure WiFi.

### 2. Boot and SSH in

```bash
ssh pi@<pi-ip>
```

### 3. Install LXD and create the homelab container

```bash
sudo snap install lxd
sudo lxd init --auto
lxc launch ubuntu:24.04 homelab
```

### 4. Install Docker inside the container

```bash
lxc exec homelab -- bash
curl -fsSL https://get.docker.com | sh
```

### 5. Deploy the stack

```bash
# Copy docker-compose.yml and .env to the Pi
scp docker-compose.yml pi@<pi-ip>:/tmp/
scp .env pi@<pi-ip>:/tmp/

# On the Pi
sudo lxc file push /tmp/docker-compose.yml homelab/opt/homelab/docker-compose.yml
sudo lxc file push /tmp/.env homelab/opt/homelab/.env
lxc exec homelab -- bash -c "cd /opt/homelab && docker compose up -d"
```

### 6. Set up LXD port proxies

```bash
# Run on the Pi for each service port
lxc config device add homelab proxy-7575 proxy \
  listen=tcp:0.0.0.0:7575 connect=tcp:redacted:7575
# ... repeat for each port
```

## Remote Access

[Tailscale](https://tailscale.com) is installed on the Pi. All services are accessible via Tailscale IP from anywhere without opening firewall ports.

See [pi-security-stack](https://github.com/josephmikhail32/pi-security-stack) for firewall and hardening config.

## Obsidian LiveSync

CouchDB backs Obsidian LiveSync. Configure the plugin with:

- URI: `http://<tailscale-ip>:5984`
- Database: `josephbrain`
- Credentials: from your `.env`
