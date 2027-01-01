#!/usr/bin/env bash
set -euo pipefail

# Create Week 4 Athena Views and export verification CSVs into evidence/week4/
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${SCRIPT_DIR}/env.sh"

OUT_DIR="${REPO_ROOT}/evidence/week4"
mkdir -p "${OUT_DIR}"

run_sql_file_to_dir "${REPO_ROOT}/sql/08-create-athena-views.sql"
run_sql_file_to_dir "${REPO_ROOT}/sql/09-query-week4-views.sql" "${OUT_DIR}"
