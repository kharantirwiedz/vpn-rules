# Connecting from your PC -- step by step

What you're setting up: **Clash Verge Rev**, the Windows mihomo client for the
family VPN. It does the smart split-tunnelling: white-listed IPs go DIRECT
through your local ISP (Beeline router), everything else exits through the
VPS `171.22.114.25` over AmneziaWG 3.1.

The profile file is already on this PC: `C:\Users\kharantirwiedz\vpn-rules\devices\pc-main.yaml`.

---

## 1. Install Clash Verge Rev

Run the downloaded installer (`Clash.Verge_2.6.0_x64-setup.exe`, in your Downloads
or Temp folder). Next -> Next -> Install. Launch it when it finishes.

## 2. Import the profile

1. In Clash Verge Rev, open **Profiles** (left sidebar).
2. Click **Import** (the "+" / New button) -> choose **Local file**.
3. Pick `C:\Users\kharantirwiedz\vpn-rules\devices\pc-main.yaml`.
4. The profile appears as a card -- **click it once to activate it**.

## 3. Turn the tunnel on

1. **Settings** (left sidebar) -> **Service Mode** -> **Install**.
   (The service runs the core as a Windows service: TUN comes up with Windows,
   no admin prompt on every boot.)
2. On the **Home** page, enable the **TUN Mode** switch.
3. Optional but recommended: in Settings, enable **Start on boot** so the
   whole thing is ready whenever you sit down.

Within a second or two the TUN adapter appears and traffic starts flowing
through the rules.

## 4. Verify (the acceptance checks)

| # | Check | How | Expected |
|---|-------|-----|----------|
| 1 | Handshake | **Proxies** page -> the `vps` card -> delay-test icon | shows a ms number (e.g. 20 ms) |
| 2 | Banned site | open a site that banned your VPS IP before | loads, shows your **home ISP IP** (check e.g. 2ip.ru) |
| 3 | Unlisted site | open any foreign site | exits via **171.22.114.25** |
| 4 | Game ping | launch a whitelisted game | ping ~= ping with VPN off (direct path confirmed) |
| 5 | DNS | do check 2's sites resolve correctly? | if wrong/slow: edit `pc-main.yaml`, change `nameserver: 192.168.1.1` to `1.1.1.1`, re-save profile |
| 6 | Propagation | edit a master list on GitHub, wait <= 1 h | device follows without re-import |

## 5. The old Amnezia client

AmneziaVPN and Clash Verge Rev both create a TUN adapter -- **use one at a
time**. Before enabling Verge's TUN: tray icon of AmneziaVPN -> right-click ->
Quit. (Verge's profile uses its own peer `10.8.1.5`, so both can coexist on
the server; they just shouldn't fight over the same routes.)

## Troubleshooting

- **Tunnel never comes up / no handshake:** make sure the FIRST rule in the
  profile is `IP-CIDR,171.22.114.25/32,DIRECT,no-resolve` (the loop-fix rule).
  Without it, mihomo's AWG3+TUN handshake silently fails (issues #3204/#3224).
- **Everything through VPN but slow sites:** DNS -- switch `nameserver` to
  `1.1.1.1` (check 5 above).
- **Rulebook not loading:** the profile pulls
  `https://raw.githubusercontent.com/kharantirwiedz/vpn-rules/main/generated/direct-ips.payload.txt`
  hourly. Until the repo is pushed to GitHub, that fetch fails gracefully and
  everything falls through to the VPN (safe). After the push, it loads itself.
- **Logs:** **Logs** page in Verge shows core activity -- useful for diagnosis.

## Day-to-day

- **Add a site/game:** edit `rules/direct-ips.txt` / `rules/games-ips.txt` on
  GitHub -> Action rebuilds -> every device follows within an hour.
- **Add a phone:** see README.md, "Owner's ops notes".