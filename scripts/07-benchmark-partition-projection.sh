#!/usr/bin/env bash
set -euo pipefail

# Benchmark Athena Partition Projection (narrow partition filter vs broad month scan)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${SCRIPT_DIR}/env.sh"

OUT_CSV="${REPO_ROOT}/evidence/week3/benchmark_partition_projection.csv"
mkdir -p "$(dirname "${OUT_CSV}")"

echo "mode,query_execution_id,data_scanned_bytes,execution_time_ms" > "${OUT_CSV}"

run_bench() {
  local mode="$1"
  local where_clause="$2"
  local sql="SELECT COUNT(*) AS rows, SUM(bytes) AS total_bytes FROM ${ATHENA_DB}.${ATHENA_TABLE} WHERE ${where_clause}"

  IFS=$'\t' read -r qid scanned_bytes exec_ms _out_s3 < <(athena_exec_and_wait "${mode}" "${sql}")
  echo "${mode},${qid},${scanned_bytes},${exec_ms}" >> "${OUT_CSV}"
  printf "%-24s | qid=%s | scanned=%s B | time=%s ms\n" "${mode}" "${qid}" "${scanned_bytes}" "${exec_ms}"
}

run_bench "filtered_day_and_hour" "year = '2026' AND month = '12' AND day = '17' AND hour = '16'"
run_bench "filtered_day_only"     "year = '2026' AND month = '12' AND day = '17'"
run_bench "unfiltered_month"      "year = '2026' AND month = '12'"
echo "Saved benchmark report: ${OUT_CSV}"
