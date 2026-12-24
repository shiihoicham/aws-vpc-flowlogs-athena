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
