#!/usr/bin/env bash
set -euo pipefail

DATA_DIR="/Users/yanniquendingwan/Ethereum/data/lighthouse"

### Config
NETWORK="mainnet"
TARGET_DIR="$DATA_DIR/$NETWORK"
LOG_DIR="/Users/yanniquendingwan/Ethereum/logs/lighthouse"

### Confirm before deleting
echo "[!!] WARNING: This will permanently delete the Lighthouse chain database for network '$NETWORK'."
echo "     Path to delete: $TARGET_DIR"
read -rp "[?] Type 'confirm' to proceed: " CONFIRM

if [[ "$CONFIRM" != "confirm" ]]; then
  echo "[i] Aborted. No changes made."
  exit 1
fi

### Stop any running Lighthouse instance
echo "[i] Stopping running Lighthouse process (if any)..."
pkill -f "lighthouse bn" || true
sleep 2

### Delete data
echo "[i] Deleting Lighthouse database at: $TARGET_DIR"
rm -rf "$TARGET_DIR"

echo "[✓] Purged database."
echo "[i] To restart Lighthouse: ./start-lighthouse.sh"
