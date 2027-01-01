#!/usr/bin/env bash
# Shared Week 1/2/3 resource identifiers and Athena CLI helpers (us-east-1)

export AWS_REGION="us-east-1"
export ACCOUNT_ID="526347969020"

export VPC_ID="vpc-0668cc2c4ce9cde50"
export VPC_NAME="flowlogs-lab-vpc"
export VPC_CIDR="10.0.0.0/16"
export SUBNET_CIDR="10.0.1.0/24"
export SUBNET_AZ="us-east-1a"

export SCANNER_SG_ID="sg-0d2e54ad94f1eb590"
export TARGET_SG_ID="sg-009b0fdb406a77433"

export S3_BUCKET="vpc-flowlogs-athena-24110093-us-east-1"
export ATHENA_DB="vpc_flowlogs_db"
export ATHENA_TABLE="vpc_flowlogs_parquet"
export ATHENA_OUTPUT="s3://${S3_BUCKET}/athena-results/"
export INSTANCE_PROFILE_NAME="LabInstanceProfile"
export KEY_NAME="flowlogs-lab-key"

export TAG_PROJECT="VPC-FlowLogs-Athena"
export TAG_OWNER="24110093"

athena_exec_and_wait() {
  # Execute one SQL statement in Athena and print: qid<TAB>scanned_bytes<TAB>exec_ms<TAB>out_s3
  local label="$1"
  local sql="$2"

  local qid
  qid="$(aws athena start-query-execution \
    --region "${AWS_REGION}" \
    --query-string "${sql}" \
    --query-execution-context "Database=${ATHENA_DB}" \
    --result-configuration "OutputLocation=${ATHENA_OUTPUT}" \
    --query "QueryExecutionId" --output text)"

  while true; do
    local state
    state="$(aws athena get-query-execution \
      --region "${AWS_REGION}" \
      --query-execution-id "${qid}" \
      --query "QueryExecution.Status.State" --output text)"
    case "${state}" in
      SUCCEEDED) break ;;
      FAILED|CANCELLED)
        local reason
        reason="$(aws athena get-query-execution \
          --region "${AWS_REGION}" \
          --query-execution-id "${qid}" \
          --query "QueryExecution.Status.StateChangeReason" --output text)"
        echo "ERROR [${label}] (${qid}): ${state} - ${reason}" >&2
        return 1
        ;;
      *) sleep 1 ;;
    esac
  done

  local stats
  stats="$(aws athena get-query-execution \
    --region "${AWS_REGION}" \
    --query-execution-id "${qid}" \
    --query "[QueryExecution.Statistics.DataScannedInBytes,QueryExecution.Statistics.EngineExecutionTimeInMillis,QueryExecution.ResultConfiguration.OutputLocation]" \
    --output text)"
  printf "%s\t%s\n" "${qid}" "${stats}"
}

split_sql_statements() {
  # Split a multi-statement .sql file into NUL-delimited "<idx>\t<stmt>" records.
  python3 - "$1" <<'PY'
import sys

lines = [l for l in open(sys.argv[1], "r", encoding="utf-8") if l.strip() and not l.lstrip().startswith("--")]
for idx, stmt in enumerate([s.strip() for s in "".join(lines).split(";") if s.strip()], start=1):
    sys.stdout.write(f"{idx}\t{stmt}\0")
PY
}

run_sql_file_to_dir() {
  # Execute all statements in $1 and optionally download each result CSV into $2 (skip download if empty).
  local sql_path="$1"
  local out_dir="${2:-}"
  local base_name
  base_name="$(basename "${sql_path}" .sql)"

  echo "=== Running ${base_name} ==="
  while IFS= read -r -d '' record; do
    local idx="${record%%$'\t'*}"
    local stmt="${record#*$'\t'}"
    local label="${base_name}_q${idx}"
    IFS=$'\t' read -r qid scanned_bytes exec_ms out_s3 < <(athena_exec_and_wait "${label}" "${stmt}")
    if [[ -n "${out_dir}" ]]; then
      mkdir -p "${out_dir}"
      local csv_dest="${out_dir}/${label}.csv"
      aws s3 cp "${out_s3}" "${csv_dest}" --region "${AWS_REGION}" >/dev/null
      echo "OK | ${label} | qid=${qid} | scanned=${scanned_bytes} B | time=${exec_ms} ms | saved=${csv_dest}"
    else
      echo "OK | ${label} | qid=${qid} | scanned=${scanned_bytes} B | time=${exec_ms} ms"
    fi
  done < <(split_sql_statements "${sql_path}")
}
