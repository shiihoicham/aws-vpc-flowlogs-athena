#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/env.sh"

echo "=== [1/4] EC2 Instances ==="
aws ec2 describe-instances \
  --region "${AWS_REGION}" \
  --filters "Name=vpc-id,Values=${VPC_ID}" "Name=tag:Project,Values=${TAG_PROJECT}" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query "Reservations[].Instances[].{Name:Tags[?Key=='Name'].Value|[0],ID:InstanceId,State:State.Name,PrivateIP:PrivateIpAddress,PublicIP:PublicIpAddress}" \
  --output table

echo "=== [2/4] VPC Flow Logs ==="
aws ec2 describe-flow-logs \
  --region "${AWS_REGION}" \
  --filter "Name=resource-id,Values=${VPC_ID}" \
  --query "FlowLogs[].{ID:FlowLogId,Status:FlowLogStatus,Interval:MaxAggregationInterval,Dest:LogDestination,DeliveryErr:DeliverLogsErrorMessage}" \
  --output table

echo "=== [3/4] S3 Parquet Flow Logs ==="
aws s3 ls "s3://${S3_BUCKET}/flow-logs/" --recursive

echo "=== [4/4] Tagged Resources (${TAG_PROJECT}) ==="
aws resourcegroupstaggingapi get-resources \
  --region "${AWS_REGION}" \
  --tag-filters "Key=Project,Values=${TAG_PROJECT}" \
  --query "ResourceTagMappingList[].{ARN:ResourceARN,Project:Tags[?Key=='Project'].Value|[0],Owner:Tags[?Key=='Owner'].Value|[0]}" \
  --output table
