#!/usr/bin/env bash
set -euo pipefail

# Run this script ON Scanner-EC2 (if using SSM Session Manager, cd /tmp first):
#   cd /tmp
#   curl -fsSL https://raw.githubusercontent.com/shiihoicham/aws-vpc-flowlogs-athena/week2-infra-traffic/scripts/04-run-traffic-nmap.sh -o 04-run-traffic-nmap.sh
#   bash 04-run-traffic-nmap.sh <TARGET_PRIVATE_IP>

TARGET_IP="${1:-}"
if [[ -z "${TARGET_IP}" ]]; then
  echo "Usage: bash $0 <TARGET_PRIVATE_IP>" >&2
  exit 1
fi

if ! command -v nmap >/dev/null 2>&1; then
  sudo dnf install -y nmap
fi

LOG_FILE="nmap_week2_$(date +%Y%m%d_%H%M%S).log"
exec > >(tee -a "${LOG_FILE}") 2>&1

echo "=== Traffic & Port Scan Simulation started at $(date -Iseconds) ==="
echo "Target Private IP: ${TARGET_IP}"

echo ""
echo "--- [Phase 1] Baseline normal traffic (ICMP + HTTP port 80 -> ACCEPT) ---"
ping -c 5 "${TARGET_IP}" || true
for i in $(seq 1 10); do
  curl -s -o /dev/null -w "HTTP req #${i}: code=%{http_code} time=%{time_total}s\n" "http://${TARGET_IP}/" || true
done

echo ""
echo "--- [Phase 2] TCP Connect Scan top 1000 ports (nmap -sT) ---"
nmap -sT -Pn --top-ports 1000 -T4 "${TARGET_IP}"

echo ""
echo "--- [Phase 3] TCP SYN Stealth Scan top 500 ports (triggers tcp_flags=2 SYN) ---"
sudo nmap -sS -Pn --top-ports 500 -T4 "${TARGET_IP}"

echo ""
echo "--- [Phase 4] Targeted sensitive services + UDP probe ---"
nmap -sT -Pn -p 21,22,23,25,53,80,110,139,443,445,1433,3306,3389,5432,6379,8080,8443 "${TARGET_IP}"
sudo nmap -sU -Pn --top-ports 20 -T4 "${TARGET_IP}"

echo ""
echo "=== Completed at $(date -Iseconds). Saved log to ${LOG_FILE} ==="
