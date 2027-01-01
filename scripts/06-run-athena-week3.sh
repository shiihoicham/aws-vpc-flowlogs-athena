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

for sql_path in "${SQL_FILES[@]}"; do
  [[ -f "${sql_path}" ]] || { echo "Skipping missing file: ${sql_path}" >&2; continue; }
  run_sql_file_to_dir "${sql_path}" "${OUT_DIR}"
done
