#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/env.sh"

# Custom 23-field format covering network tuple, instance context, TCP flags, and traffic path
LOG_FORMAT='${version} ${account-id} ${interface-id} ${srcaddr} ${dstaddr} ${srcport} ${dstport} ${protocol} ${packets} ${bytes} ${start} ${end} ${action} ${log-status} ${vpc-id} ${subnet-id} ${instance-id} ${tcp-flags} ${type} ${pkt-srcaddr} ${pkt-dstaddr} ${flow-direction} ${traffic-path}'

echo "=== [1/2] Checking existing VPC Flow Logs on ${VPC_ID} ==="
EXISTING_FL="$(aws ec2 describe-flow-logs \
  --region "${AWS_REGION}" \
  --filter "Name=resource-id,Values=${VPC_ID}" \
  --query "FlowLogs[?FlowLogStatus=='ACTIVE'].FlowLogId | [0]" --output text)"

if [[ "${EXISTING_FL}" != "None" && -n "${EXISTING_FL}" ]]; then
  echo "Active Flow Log already exists: ${EXISTING_FL}"
else
  aws ec2 create-flow-logs \
    --region "${AWS_REGION}" \
    --resource-type VPC \
    --resource-ids "${VPC_ID}" \
    --traffic-type ALL \
    --log-destination-type s3 \
    --log-destination "arn:aws:s3:::${S3_BUCKET}/flow-logs" \
    --max-aggregation-interval 60 \
    --log-format "${LOG_FORMAT}" \
    --destination-options "FileFormat=parquet,HiveCompatiblePartitions=true,PerHourPartition=true" \
    --tag-specifications "ResourceType=vpc-flow-log,Tags=[{Key=Name,Value=flowlogs-lab-vpc-parquet},{Key=Project,Value=${TAG_PROJECT}},{Key=Owner,Value=${TAG_OWNER}}]"
fi

echo "=== [2/2] Flow Log Status ==="
aws ec2 describe-flow-logs \
  --region "${AWS_REGION}" \
  --filter "Name=resource-id,Values=${VPC_ID}" \
  --query "FlowLogs[].{ID:FlowLogId,Status:FlowLogStatus,Format:LogDestinationType,Interval:MaxAggregationInterval,Dest:LogDestination,DeliveryErr:DeliverLogsErrorMessage}" \
  --output table
