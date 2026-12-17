#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/env.sh"

MODE="${1:-stop}"

INSTANCE_IDS="$(aws ec2 describe-instances \
  --region "${AWS_REGION}" \
  --filters "Name=vpc-id,Values=${VPC_ID}" "Name=tag:Project,Values=${TAG_PROJECT}" "Name=instance-state-name,Values=pending,running,stopped" \
  --query "Reservations[].Instances[].InstanceId" --output text)"

if [[ -z "${INSTANCE_IDS}" || "${INSTANCE_IDS}" == "None" ]]; then
  echo "No Week 2 EC2 instances found in ${VPC_ID}."
  exit 0
fi

if [[ "${MODE}" == "--terminate" ]]; then
  echo "Terminating EC2 instances: ${INSTANCE_IDS}"
  aws ec2 terminate-instances --region "${AWS_REGION}" --instance-ids ${INSTANCE_IDS}
else
  echo "Stopping EC2 instances (use --terminate to delete): ${INSTANCE_IDS}"
  aws ec2 stop-instances --region "${AWS_REGION}" --instance-ids ${INSTANCE_IDS}
fi
