#!/usr/bin/env bash
# =============================================================================
# refresh-tunnel-vps.sh -- VPS server-side health + repair for the tunnel.
#
# Checks, in order:
#   1. the amnezia-awg2 container is running   -> starts it if not
#   2. awg0 interface exists inside the container
#   3. the AWG udp port is published by docker
#   4. per-peer handshake + transfer -- a stale "latest handshake" means the
#      tunnel is dead for that peer until its next keepalive revives it
#
# Usage (from Windows):
#   $env:SSH_ASKPASS = "$env:TEMP\askpass.cmd"; $env:SSH_ASKPASS_REQUIRE = 'force'
#   Get-Content scripts\refresh-tunnel-vps.sh -Raw | ssh root@171.22.114.25 "tr -d '\r' | bash"
# (the tr -d '\r' matters: PowerShell's pipe to a native command adds CR to
#  every line, and bash would glue it onto the last word -- "show\r".)
# Or on the VPS directly, once the repo is cloned there.
# =============================================================================
set -u

CONTAINER=amnezia-awg2
AWG_PORT=30166

echo "== 1. container =="
if docker ps --format '{{.Names}}' | grep -qx "$CONTAINER"; then
  echo "   $CONTAINER: running"
else
  echo "   $CONTAINER: NOT running -- starting"
  if ! docker start "$CONTAINER"; then echo "   FAIL: docker start failed"; exit 1; fi
fi

echo "== 2. awg0 interface =="
if docker exec "$CONTAINER" ip link show awg0 >/dev/null 2>&1; then
  echo "   awg0: present"
else
  echo "   WARN: awg0 missing inside container -- check /opt/amnezia/awg/awg0.conf"
fi

echo "== 3. udp/$AWG_PORT published =="
if docker port "$CONTAINER" 2>/dev/null | grep -q "$AWG_PORT"; then
  echo "   published"
else
  echo "   WARN: udp/$AWG_PORT not published by docker -- peers cannot reach awg"
fi

echo "== 4. peers (handshake + transfer) =="
docker exec "$CONTAINER" awg show