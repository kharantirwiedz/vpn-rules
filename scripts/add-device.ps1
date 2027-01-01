# =============================================================================
# add-device.ps1 -- add a new device to the VPN (owner side, one command).
#
# Does everything up to "send the file to the device":
#   1. generates a WireGuard keypair on the VPS (inside the awg container)
#   2. appends a [Peer] block to awg0.conf (next free 10.8.1.x), copies it
#      into the container and hot-applies it with `awg syncconf` (no restart),
#      then adds the kernel route the syncconf misses (else one-way tunnel)
#   3. writes devices/<name>.yaml from devices/pc-main.yaml as template:
#      swaps tunnel IP + private key, mobile-friendly DNS, log-level info
#   4. git commit + push (so the device can import by URL too)
#
# Then on the device: install app -> import devices/<name>.yaml -> connect.
# Phone extra: battery -> Unrestricted + autostart, or the ROM kills the
# tunnel overnight (see README "For relatives").
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File scripts\add-device.ps1 -Name phone-main
#   powershell -ExecutionPolicy Bypass -File scripts\add-device.ps1 -Name kin-android -TunnelIp 10.8.1.9 -NoPush
# =============================================================================
param(
  [Parameter(Mandatory = $true)][string]$Name,
  [string]$TunnelIp = '',          # defaults to next free 10.8.1.x on the VPS
  [switch]$NoPush
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$vps = 'root@171.22.114.25'
$conf = '/opt/amnezia/amnezia-awg2/awg0.conf'
$containerConf = '/opt/amnezia/awg/awg0.conf'

# ssh needs the askpass helper (cached credentials)
if (-not $env:SSH_ASKPASS) {
  $env:SSH_ASKPASS = Join-Path $env:TEMP 'askpass.cmd'
  $env:SSH_ASKPASS_REQUIRE = 'force'
}

function Vps([string]$cmd) {
  $out = ssh $vps $cmd 2>$null
  if ($LASTEXITCODE -ne 0) { throw "VPS command failed: $cmd" }
  return ($out | Out-String).Trim()
}

# --- 1. keypair on the VPS -----------------------------------------------------
$priv = Vps 'docker exec amnezia-awg2 awg genkey'
$pub  = Vps "echo '$priv' | docker exec -i amnezia-awg2 awg pubkey"
$psk  = (Select-String -Path (Join-Path $repo 'devices\pc-main.yaml') `
        -Pattern 'pre-shared-key: (\S+)').Matches[0].Groups[1].Value   # reuse the family's shared PSK

# --- 2. pick a tunnel IP (next free on the VPS) --------------------------------
if (-not $TunnelIp) {
  $used = (Vps "grep -oP 'AllowedIPs = 10\.8\.1\.\K\d+' $conf") -split "`n" |
    ForEach-Object { [int]$_.Trim() }
  $TunnelIp = '10.8.1.' + ((($used | Measure-Object -Maximum).Maximum) + 1)
}

# --- 3. append [Peer] + hot-apply ------------------------------------------------
# NOTE the leading \n: the conf may end without a trailing newline, and a bare
# "[Peer]" would then glue onto the last AllowedIPs line. Blank line = harmless.
Vps ("printf '\n[Peer]\n# %s - added %s\nPublicKey = %s\nPresharedKey = %s\nAllowedIPs = %s/32\n' " +
     "'$Name' '$(Get-Date -Format yyyy-MM-dd)' '$pub' '$psk' '$TunnelIp' >> $conf")
Vps "docker cp $conf amnezia-awg2:$containerConf && docker exec amnezia-awg2 awg syncconf awg0 $containerConf"
# syncconf loads the peer but does NOT add the kernel route -- without it the
# VPS answers the device into the docker bridge instead of back through the
# tunnel: one-way tunnel (keepalives flow, every TCP dial times out).
# awg-quick adds these routes on container start; hot-applied peers need them
# by hand. (aphone 2027-01-01: this was the phone-stall root cause.)
Vps "docker exec amnezia-awg2 ip route replace $TunnelIp dev awg0 scope link"

# --- 4. device yaml from the PC template -----------------------------------------
$y = Get-Content (Join-Path $repo 'devices\pc-main.yaml') -Raw
$y = $y -replace 'pc-main\.yaml', "$Name.yaml" `
        -replace 'for this PC \(Clash Verge Rev profile\)', 'for this device' `
        -replace '# Import: Clash Verge Rev -> Profiles -> Import \(local file\) -> this file\.',
                 '# Import: app -> Profiles -> import (local file, or URL for phones) -> this file.' `
        -replace 'ip: 10\.8\.1\.5/32', "ip: $TunnelIp/32" `
        -replace 'private-key: \S+', "private-key: $priv" `
        -replace 'log-level: debug[^\r\n]*', 'log-level: info' `
        -replace '(?s)    - 192\.168\.1\.1.*?re-save the profile\.',
                 "    - 77.88.8.8             # Yandex DNS -- fast in RU, reachable from`n                            # mobile data AND Wi-Fi (phone-friendly)`n    - 1.1.1.1               # global fallback"

$dst = Join-Path $repo "devices\$Name.yaml"
[System.IO.File]::WriteAllText($dst, $y)
'device file : devices\' + $Name + '.yaml  (tunnel ' + $TunnelIp + ', keys set)'

# --- 5. git ----------------------------------------------------------------------
if (-not $NoPush) {
  git -C $repo add "devices\$Name.yaml"
  git -C $repo commit -m "devices: add $Name.yaml (tunnel $TunnelIp)" | Out-Null
  git -C $repo pull --rebase origin main | Out-Null
  git -C $repo push origin main | Out-Null
  'git         : committed + pushed'
} else {
  'git         : skipped (-NoPush) -- devices\' + $Name + '.yaml is local only'
}

''
'verify on VPS : ssh root@171.22.114.25, then: docker exec amnezia-awg2 awg show | grep -B2 -A4 ' + $TunnelIp
'on the device : install app -> import devices\' + $Name + '.yaml -> connect.'