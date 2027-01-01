#!/usr/bin/env bash
set -euo pipefail

# Run ON Scanner-EC2 against Target-EC2 private IP:
#   bash 09-run-traffic-week4.sh <TARGET_PRIVATE_IP>
# Simulates low-and-slow nmap -T2 scanning across multiple 1-minute windows plus SSH brute-force probing.

TARGET_IP="${1:-}"
if [[ -z "${TARGET_IP}" ]]; then
  echo "Usage: bash $0 <TARGET_PRIVATE_IP>" >&2
  exit 1
fi

SLOW_SCAN_PORTS="${SLOW_SCAN_PORTS:-150}"
SSH_ATTEMPTS="${SSH_ATTEMPTS:-45}"
SSH_INTERVAL_SEC="${SSH_INTERVAL_SEC:-1.0}"

if ! command -v nmap >/dev/null 2>&1; then
  sudo dnf install -y nmap
fi

LOG_FILE="nmap_week4_$(date -u +%Y%m%d_%H%M%S).log"
exec > >(tee -a "${LOG_FILE}") 2>&1

echo "=== Week 4 Traffic Simulation started at $(date -u -Iseconds) ==="
echo "Target Private IP: ${TARGET_IP} | SLOW_SCAN_PORTS=${SLOW_SCAN_PORTS} | SSH_ATTEMPTS=${SSH_ATTEMPTS}"

echo ""
echo "--- [Phase 1] Baseline HTTP traffic (port 80 -> ACCEPT) ---"
for i in $(seq 1 5); do
  curl -s -o /dev/null -w "HTTP req #${i}: code=%{http_code} time=%{time_total}s\n" "http://${TARGET_IP}/" || true
done

echo ""
echo "--- [Phase 2] Slow Port Scan (nmap -sS -T2 across >1 minute window) ---"
sudo nmap -sS -Pn -T2 --top-ports "${SLOW_SCAN_PORTS}" --max-retries 1 --host-timeout 6m "${TARGET_IP}"

echo ""
echo "--- [Phase 3] SSH Brute-Force Probe (repeated TCP SYN attempts on port 22 -> REJECT) ---"
python3 - "${TARGET_IP}" "${SSH_ATTEMPTS}" "${SSH_INTERVAL_SEC}" <<'PY'
import socket
import sys
import time

target_ip = sys.argv[1]
attempts = int(sys.argv[2])
interval = float(sys.argv[3])

for i in range(1, attempts + 1):
    sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    sock.settimeout(0.5)
    try:
        err = sock.connect_ex((target_ip, 22))
    finally:
        sock.close()
    if i == 1 or i % 15 == 0 or i == attempts:
        print(f"SSH probe #{i}/{attempts}: connect_ex={err}", flush=True)
    time.sleep(interval)
PY

echo ""
echo "=== Completed at $(date -u -Iseconds). Saved log to ${LOG_FILE} ==="
