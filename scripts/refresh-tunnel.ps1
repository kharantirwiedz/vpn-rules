# =============================================================================
# refresh-tunnel.ps1 -- "make the VPN work NOW" button for this Windows PC.
#
# What it does:
#   1. deletes mihomo's rule-provider cache -- otherwise a restarted core
#      trusts it for up to `interval` (1 h) and keeps serving the stale
#      rulebook (see component/resource/fetcher.go in mihomo's source)
#   2. restarts the core -- clash-verge-service respawns it, TUN is rebuilt
#   3. verifies the whole path: core process up, Meta TUN adapter up,
#      mixed port 7897 answering end-to-end through the tunnel
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File scripts\refresh-tunnel.ps1
#
# Lighter variant (rules only, no verification): scripts\refresh-rules.ps1
# =============================================================================

$ErrorActionPreference = 'SilentlyContinue'

# --- 0. sanity: service + core present? --------------------------------------
$svc = Get-Process clash-verge-service
$core = Get-Process verge-mihomo
if (-not $svc) { 'WARN: clash-verge-service not running -- open Verge, click INSTALL SERVICE.' }
if (-not $core) { 'WARN: verge-mihomo not running -- service should respawn it; waiting...'; Start-Sleep 5; $core = Get-Process verge-mihomo }

# --- 1. drop stale rulebook caches -------------------------------------------
# runtime copy = what the core routes by; AppData copy = what Verge's GUI shows
$rtCache = 'C:\ProgramData\clash-verge-service\users\*\runtime\ruleset\*.txt'
$appCache = (Join-Path $env:APPDATA 'io.github.clash-verge-rev.clash-verge-rev\ruleset\*.txt')
Get-ChildItem $rtCache | ForEach-Object { 'stale cache: ' + $_.Name + ' (' + $_.LastWriteTime + ')' }
Remove-Item $rtCache, $appCache -Force

# --- 2. restart the core ------------------------------------------------------
$old = if ($core) { $core.Id } else { '(none)' }
Stop-Process -Name verge-mihomo -Force
Start-Sleep 8

# --- 3. verify ----------------------------------------------------------------
$new = Get-Process verge-mihomo
if ($new) { 'core restarted: pid ' + $old + ' -> ' + $new.Id }
else { 'FAIL: no core after restart -- check the Verge tray.'; exit 1 }

$tun = Get-NetAdapter | Where-Object { $_.Name -eq 'Meta' -or $_.InterfaceDescription -match 'Mihomo|wintun' }
if ($tun) { 'TUN adapter: ' + $tun.Name + ' = ' + $tun.Status }
else { 'WARN: no TUN adapter visible yet' }

$code = curl.exe -s -o NUL -w '%{http_code}' --max-time 12 -x http://127.0.0.1:7897 https://www.gstatic.com/generate_204
if ($code -eq '204') { 'end-to-end through tunnel: OK (204 via :7897)' }
else { 'WARN: proxy test got ' + $code + ' -- wait a few seconds and retry' }

$cache = Get-ChildItem 'C:\ProgramData\clash-verge-service\users\*\runtime\ruleset\direct-ips.txt'
if ($cache) { 'rulebook: ' + (Get-Content $cache.FullName).Count + ' lines, written ' + $cache.LastWriteTime }