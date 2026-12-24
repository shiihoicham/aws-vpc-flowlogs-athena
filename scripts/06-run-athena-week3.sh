#!/usr/bin/env bash
set -euo pipefail

# Execute Week 3 Athena SQL files via AWS CLI and download CSV results into evidence/week3/
# Usage: ./scripts/06-run-athena-week3.sh [sql/05-detect-anomalous-ports-and-flags.sql ...]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${SCRIPT_DIR}/env.sh"

OUT_DIR="${REPO_ROOT}/evidence/week3"
mkdir -p "${OUT_DIR}"

if [[ "$#" -gt 0 ]]; then
  SQL_FILES=("$@")
else
  SQL_FILES=(
    "${REPO_ROOT}/sql/05-detect-anomalous-ports-and-flags.sql"
    "${REPO_ROOT}/sql/06-separate-external-vs-internal.sql"
    "${REPO_ROOT}/sql/07-volume-spike-and-reject-ratio.sql"
  )
fi

split_sql_statements() {
  python3 - "$1" <<'PY'
import sys

lines = [l for l in open(sys.argv[1], "r", encoding="utf-8") if l.strip() and not l.lstrip().startswith("--")]
for idx, stmt in enumerate([s.strip() for s in "".join(lines).split(";") if s.strip()], start=1):
    sys.stdout.write(f"{idx}\t{stmt}\0")
PY
}

for sql_path in "${SQL_FILES[@]}"; do
  [[ -f "${sql_path}" ]] || { echo "Skipping missing file: ${sql_path}" >&2; continue; }
  base_name="$(basename "${sql_path}" .sql)"
  echo "=== Running ${base_name} ==="
  while IFS= read -r -d '' record; do
    idx="${record%%$'\t'*}"
    stmt="${record#*$'\t'}"
    label="${base_name}_q${idx}"
    csv_dest="${OUT_DIR}/${label}.csv"
    IFS=$'\t' read -r qid scanned_bytes exec_ms out_s3 < <(athena_exec_and_wait "${label}" "${stmt}")
    aws s3 cp "${out_s3}" "${csv_dest}" --region "${AWS_REGION}" >/dev/null
    echo "OK | ${label} | qid=${qid} | scanned=${scanned_bytes} B | time=${exec_ms} ms | saved=${csv_dest}"
  done < <(split_sql_statements "${sql_path}")
done
