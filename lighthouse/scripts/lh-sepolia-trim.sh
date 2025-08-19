#!/usr/bin/env bash
set -euo pipefail

# --------- CONFIG (edit if needed) ----------
NETWORK="sepolia"

# Lighthouse DATA_DIR lives on SSD per your setup
DATA_BASE="/Users/yanniquendingwan/Ethereum/data/lighthouse"
BEACON_DIR="$DATA_BASE/$NETWORK/beacon"

# Your existing Sepolia start script (absolute path)
START_SCRIPT="/Users/yanniquendingwan/blockchain/blockchain-node-infra/lighthouse/scripts/start-lighthouse-sepolia-purge.sh"

# REST endpoint (from your Sepolia script)
REST_ADDR="127.0.0.1"
REST_PORT="15052"

# Threshold in GB; purge when beacon dir strictly exceeds this
THRESHOLD_GB="${THRESHOLD_GB:-15}"

# PATH for cron (macOS cron has a minimal env)
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

# Optional log file
#LOGFILE="/Users/yanniquendingwan/Library/Logs/lh-sepolia-trim.log"
LOGFILE="/Users/yanniquendingwan/Ethereum/logs/lh-sepolia-trim.log"

# Lock dir (prevents overlapping runs)
LOCKDIR="/tmp/lh-sepolia-trim.lock"
# --------------------------------------------

log() {
  local ts; ts="$(date '+%Y-%m-%d %H:%M:%S')"
  echo "[$ts] $*" | tee -a "$LOGFILE"
}

# Ensure tools exist
for cmd in du awk pkill pgrep curl; do
  command -v "$cmd" >/dev/null 2>&1 || { log "Missing command: $cmd"; exit 1; }
done

# Acquire lock
if ! mkdir "$LOCKDIR" 2>/dev/null; then
  log "Another run is in progress; exiting."
  exit 0
fi
trap 'rmdir "$LOCKDIR" 2>/dev/null || true' EXIT INT TERM

# Sanity
if [ ! -x "$START_SCRIPT" ]; then
  log "Start script not executable or missing: $START_SCRIPT"
  exit 1
fi

# Ensure dir exists (fresh checkpoint sync will populate if empty)
mkdir -p "$BEACON_DIR"

# Compute size in whole GB
SIZE_GB="$(du -sk "$BEACON_DIR" | awk '{printf "%.0f", $1/1024/1024}')"
log "Beacon dir: $BEACON_DIR — size: ${SIZE_GB} GB (threshold: ${THRESHOLD_GB} GB)"

# If under or equal to threshold, nothing to do
if [ "${SIZE_GB:-0}" -le "${THRESHOLD_GB:-15}" ]; then
  log "Under threshold; nothing to do."
  exit 0
fi

# Stop only Sepolia BN
log "Threshold exceeded; stopping Lighthouse ($NETWORK)…"
pkill -f "lighthouse bn.*--network ${NETWORK}" || true

# Wait up to ~30s for clean exit
for i in $(seq 1 30); do
  if ! pgrep -f "lighthouse bn.*--network ${NETWORK}" >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

# Purge beacon DB (no backup to save space)
log "Purging $BEACON_DIR …"
rm -rf "$BEACON_DIR"
mkdir -p "$BEACON_DIR"

# Restart
log "Restarting Lighthouse ($NETWORK)…"
nohup "$START_SCRIPT" >/dev/null 2>&1 &

# Wait up to 60s for REST to come up
for i in $(seq 1 30); do
  if curl -fsS "http://${REST_ADDR}:${REST_PORT}/eth/v1/node/health" >/dev/null 2>&1; then
    log "REST is up on ${REST_ADDR}:${REST_PORT}. Done."
    exit 0
  fi
  sleep 2
done

log "WARN: REST did not respond within 60s; check logs at /Users/yanniquendingwan/Ethereum/logs/lighthouse/lighthouse-${NETWORK}.out"
exit 0

0 */2 * * * /bin/bash -lc '/Users/yanniquendingwan/blockchain/blockchain-node-infra/lighthouse/scripts/lh-sepolia-trim.sh >> /Users/yanniquendingwan/Ethereum/logs/lh-sepolia-trim.cron.log 2>&1'