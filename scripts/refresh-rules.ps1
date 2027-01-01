# =============================================================================
# refresh-rules.ps1 -- force the running mihomo core to re-pull the rulebook NOW.
#
# Why this exists:
#   mihomo caches each rule-provider payload on disk and, on startup, TRUSTS
#   that cache while it is younger than `interval` (1 h here). Verge's
#   per-profile refresh re-reads the profile only -- it never re-pulls the
#   rule provider -- and tray -> Restart alone also keeps the stale copy.
#   Deleting the cache file forces the next core start to pull fresh.
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File scripts\refresh-rules.ps1
#
# Safe to run any time; the service respawns the core within ~2 s.
# =============================================================================

$ErrorActionPreference = 'SilentlyContinue'

$rtCache  = 'C:\ProgramData\clash-verge-service\users\*\runtime\ruleset\*.txt'
$appCache = (Join-Path $env:APPDATA 'io.github.clash-verge-rev.clash-verge-rev\ruleset\*.txt')

# 1. report + delete stale caches (service runtime = what the core routes by;
#    AppData = what the Verge GUI displays on its Rules page)
$stale = Get-ChildItem $rtCache
if ($stale) { $stale | ForEach-Object { 'stale cache: ' + $_.FullName + ' (' + $_.LastWriteTime + ')' } }
Remove-Item $rtCache, $appCache -Force

# 2. restart the core -- clash-verge-service respawns it, and with no cache
#    present the fetcher pulls the payload immediately on startup
$old = (Get-Process verge-mihomo).Id
Stop-Process -Name verge-mihomo -Force

# 3. verify the fresh pull landed
Start-Sleep 8
$cache = Get-ChildItem 'C:\ProgramData\clash-verge-service\users\*\runtime\ruleset\direct-ips.txt'
if ($cache) {
  'core restarted (was pid ' + $old + ').'
  'rulebook cache: ' + (Get-Content $cache.FullName).Count + ' lines, written ' + $cache.LastWriteTime
} else {
  'WARN: cache not rewritten yet -- open the Verge tray or run this script again in a few seconds.'
}