#!/usr/bin/env bash
set -euo pipefail

# Full end-of-course Lab cleanup for VPC, EC2, Flow Logs, Glue/Athena, and S3.
# Defaults to dry-run; pass --confirm to execute deletions.
# Optional: KEEP_S3=1 to preserve the S3 bucket while tearing down compute/network.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/env.sh"

CONFIRM="${1:-}"
KEEP_S3="${KEEP_S3:-0}"

if [[ "${CONFIRM}" != "--confirm" ]]; then
  echo "DRY-RUN mode. Re-run with --confirm to delete AWS lab resources in ${VPC_ID} (${AWS_REGION})."
  echo "Planned steps: EC2 instances -> VPC Flow Logs -> Athena/Glue views/table/db -> S3 (${S3_BUCKET}, KEEP_S3=${KEEP_S3}) -> SGs/KeyPair/Subnets/IGW/VPC."
  exit 0
fi

echo "=== [1/5] Terminating EC2 instances in ${VPC_ID} ==="
INSTANCE_IDS="$(aws ec2 describe-instances \
  --region "${AWS_REGION}" \
  --filters "Name=vpc-id,Values=${VPC_ID}" "Name=tag:Project,Values=${TAG_PROJECT}" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query "Reservations[].Instances[].InstanceId" --output text)"
if [[ -n "${INSTANCE_IDS}" && "${INSTANCE_IDS}" != "None" ]]; then
  aws ec2 terminate-instances --region "${AWS_REGION}" --instance-ids ${INSTANCE_IDS} >/dev/null
  aws ec2 wait instance-terminated --region "${AWS_REGION}" --instance-ids ${INSTANCE_IDS}
  echo "Terminated: ${INSTANCE_IDS}"
fi

echo "=== [2/5] Deleting VPC Flow Logs ==="
FL_IDS="$(aws ec2 describe-flow-logs \
  --region "${AWS_REGION}" \
  --filter "Name=resource-id,Values=${VPC_ID}" \
  --query "FlowLogs[].FlowLogId" --output text)"
if [[ -n "${FL_IDS}" && "${FL_IDS}" != "None" ]]; then
  aws ec2 delete-flow-logs --region "${AWS_REGION}" --flow-log-ids ${FL_IDS}
  echo "Deleted Flow Logs: ${FL_IDS}"
fi

echo "=== [3/5] Dropping Athena Views, Table, and Database ==="
athena_exec_and_wait "drop_view_alerts" "DROP VIEW IF EXISTS ${ATHENA_DB}.v_port_scan_alerts" >/dev/null
athena_exec_and_wait "drop_view_ext"    "DROP VIEW IF EXISTS ${ATHENA_DB}.v_external_scanners" >/dev/null
athena_exec_and_wait "drop_table"       "DROP TABLE IF EXISTS ${ATHENA_DB}.${ATHENA_TABLE}" >/dev/null
athena_exec_and_wait "drop_db"          "DROP DATABASE IF EXISTS ${ATHENA_DB}" >/dev/null
echo "Dropped ${ATHENA_DB} objects."

echo "=== [4/5] Cleaning S3 Bucket (${S3_BUCKET}, KEEP_S3=${KEEP_S3}) ==="
if [[ "${KEEP_S3}" != "1" ]] && aws s3api head-bucket --bucket "${S3_BUCKET}" --region "${AWS_REGION}" >/dev/null 2>&1; then
  aws s3 rm "s3://${S3_BUCKET}" --recursive --region "${AWS_REGION}"
  aws s3api delete-bucket --bucket "${S3_BUCKET}" --region "${AWS_REGION}"
  echo "Deleted S3 bucket: ${S3_BUCKET}"
fi

echo "=== [5/5] Deleting Key Pair, Security Groups, Subnets, Route Tables, IGW, and VPC ==="
aws ec2 delete-key-pair --region "${AWS_REGION}" --key-name "${KEY_NAME}" >/dev/null 2>&1 || true

for sg in "${SCANNER_SG_ID}" "${TARGET_SG_ID}"; do
  aws ec2 delete-security-group --region "${AWS_REGION}" --group-id "${sg}" >/dev/null 2>&1 || true
done

for sub in $(aws ec2 describe-subnets --region "${AWS_REGION}" --filters "Name=vpc-id,Values=${VPC_ID}" --query "Subnets[].SubnetId" --output text); do
  aws ec2 delete-subnet --region "${AWS_REGION}" --subnet-id "${sub}" >/dev/null 2>&1 || true
done

for igw in $(aws ec2 describe-internet-gateways --region "${AWS_REGION}" --filters "Name=attachment.vpc-id,Values=${VPC_ID}" --query "InternetGateways[].InternetGatewayId" --output text); do
  aws ec2 detach-internet-gateway --region "${AWS_REGION}" --internet-gateway-id "${igw}" --vpc-id "${VPC_ID}" || true
  aws ec2 delete-internet-gateway --region "${AWS_REGION}" --internet-gateway-id "${igw}" || true
done

for rtb in $(aws ec2 describe-route-tables --region "${AWS_REGION}" --filters "Name=vpc-id,Values=${VPC_ID}" --query "RouteTables[?Associations[?Main!=true]].RouteTableId" --output text); do
  for assoc in $(aws ec2 describe-route-tables --region "${AWS_REGION}" --route-table-ids "${rtb}" --query "RouteTables[0].Associations[?!Main].RouteTableAssociationId" --output text); do
    aws ec2 disassociate-route-table --region "${AWS_REGION}" --association-id "${assoc}" || true
  done
  aws ec2 delete-route-table --region "${AWS_REGION}" --route-table-id "${rtb}" || true
done

aws ec2 delete-vpc --region "${AWS_REGION}" --vpc-id "${VPC_ID}" >/dev/null 2>&1 && echo "Deleted VPC: ${VPC_ID}" || echo "VPC ${VPC_ID} already deleted or still has dependencies."
