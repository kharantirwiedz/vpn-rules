# vpn-rules

Central rulebook + device configs for the family VPN
(AmneziaWG 3.1 on VPS `171.22.114.25`, port 30166).

## How it works

Every device runs a mihomo client (Clash Verge Rev on Windows,
Clash Meta for Android on phones). Each client:

- pulls the rulebook from this repo **hourly**,
- sends **white-listed IPs** (`rules/`) DIRECT through the local ISP,
- sends **everything else** through the VPS tunnel.

No silent fallback: if the tunnel dies, tunneled traffic stalls
(auto-reconnect tries), whitelisted sites keep working.

## For relatives (3 steps)

1. **Install the app** -- Clash Verge Rev (Windows) or Clash Meta for Android (phone).
2. **Import your device config** -- `devices/<your-name>.yaml` from this repo
   (or the link you were sent): in the app, *Profiles -> Import -> local file*.
3. **Turn it on.** That's all -- rule updates arrive on their own, you never
   touch it again.

On Android, set the app's battery usage to **Unrestricted** (so the phone's
ROM doesn't kill the tunnel overnight).

## Layout

| Path | What it is |
|------|------------|
| `rules/direct-ips.txt` | MASTER white-IP list (seeded: 13,129 Russian CIDRs) |
| `rules/games-ips.txt` | MASTER game server IPs -- fill in later |
| `rules/manual-adds.txt` | MASTER ad-hoc additions (sites kin report) |
| `generated/direct-ips.payload.txt` | merged payload, rebuilt by the Action |
| `devices/*.yaml` | one "everything file" per device (keys inside) |
| `.github/workflows/build.yml` | rebuilds the payload on every master-list edit |
| `docs/pc-setup-guide.md` | step-by-step guide for the Windows PC |

## Owner's ops notes

- **Add a site or game:** edit the matching `rules/*.txt` in the GitHub web UI.
  The Action rebuilds the payload; every device picks it up within an hour.
- **Add a device:** on the VPS: `awg genkey` -> append a `[Peer]` block to
  `/opt/amnezia/amnezia-awg2/awg0.conf` -> `docker cp` into the container ->
  `docker exec amnezia-awg2 awg syncconf awg0 /opt/amnezia/awg/awg0.conf`.
  Then copy `devices/pc-main.yaml`, swap the keys + tunnel IP, send the file.
  ~2 minutes per device.
- **Device configs contain private keys** and live in this public repo --
  acceptable for WireGuard-class keys. If it ever bothers anyone, move
  `devices/` to a private repo.
- **The loop-fix rule must stay first** in every device config:
  `IP-CIDR,171.22.114.25/32,DIRECT,no-resolve` (mihomo AWG3+TUN silent
  handshake failure, issues #3204/#3224).

## Current peers on the VPS

| Tunnel IP | Device |
|-----------|--------|
| 10.8.1.1 | (existing Amnezia client) |
| 10.8.1.2 | (existing client) |
| 10.8.1.3 | (existing client) |
| 10.8.1.4 | (existing client) |
| 10.8.1.5 | **this PC -- Clash Verge Rev** (`devices/pc-main.yaml`) |