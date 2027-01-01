#!/usr/bin/env bash
# =============================================================================
# refresh-tunnel-linux.sh -- Linux twin of refresh-tunnel.ps1: "make the VPN
# work NOW" for a standalone mihomo client (no Verge service on Linux).
#
# What it does:
#   1. deletes mihomo's rule-provider cache -- the core trusts it for up to
#      `interval` (1 h), so a plain restart would keep the stale rulebook
#   2. restarts mihomo (systemd --user if a unit exists, else relaunches it)
#   3. verifies: new pid, TUN adapter present, mixed port answering
#
# Edit DATA_DIR / MIHOMO_BIN below to match the device's layout, then:
#   bash scripts/refresh-tunnel-linux.sh
# =============================================================================
set -u

DATA_DIR="$HOME/.config/mihomo"   # where mihomo runs with -d (config.yaml + ruleset/)
MIHOMO_BIN="mihomo"               # binary name on PATH
MIXED_PORT=7897
TUN_NAME="Meta"

# --- 1. drop stale rulebook caches -------------------------------------------
if ls "$DATA_DIR"/ruleset/*.txt >/dev/null 2>&1; then
  echo "stale caches:"
  ls -l "$DATA_DIR"/ruleset/*.txt | awk '{ print "   " $NF " (" $6 " " $7 " " $8 ")" }'
  rm -f "$DATA_DIR"/ruleset/*.txt
fi

# --- 2. restart mihomo --------------------------------------------------------
find_pid() { pgrep -x verge-mihomo || pgrep -x mihomo | head -1; }
OLD_PID="$(find_pid)"

if systemctl --user list-units --type=service 2>/dev/null | grep -q mihomo; then
  systemctl --user restart mihomo
  echo "restarted via systemd --user"
else
  [ -n "${OLD_PID:-}" ] && pkill -x verge-mihomo || pkill -x mihomo
  sleep 1
  nohup "$MIHOMO_BIN" -d "$DATA_DIR" >/dev/null 2>&1 &
  echo "restarted manually (was pid ${OLD_PID:-none})"
fi
sleep 5

# --- 3. verify ----------------------------------------------------------------
NEW_PID="$(find_pid)"
if [ -n "${NEW_PID:-}" ]; then
  echo "core up: pid ${NEW_PID}"
else
  echo "FAIL: mihomo not running after restart"
  exit 1
fi

if ip link show "$TUN_NAME" >/dev/null 2>&1; then
  echo "TUN adapter: $TUN_NAME present"
else
  echo "WARN: no $TUN_NAME adapter yet -- wait a few seconds and re-check"
fi

CODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time 12 -x "http://127.0.0.1:$MIXED_PORT" https://www.gstatic.com/generate_204)"
if [ "$CODE" = "204" ]; then
  echo "end-to-end through tunnel: OK (204 via :$MIXED_PORT)"
else
  echo "WARN: proxy test got $CODE -- wait a few seconds and retry"
fi

CACHE="$DATA_DIR/ruleset/direct-ips.txt"
if [ -f "$CACHE" ]; then
  echo "rulebook: $(wc -l < "$CACHE") lines, written $(date -r "$CACHE" '+%H:%M:%S')"
fi