#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/env.sh"

INSTANCE_TYPE="${INSTANCE_TYPE:-t3.micro}"
ADMIN_CIDR="${ADMIN_CIDR:-}"

if [[ -z "${ADMIN_CIDR}" ]]; then
  PUBLIC_IP="$(curl -s --max-time 5 https://checkip.amazonaws.com || true)"
  if [[ -n "${PUBLIC_IP}" ]]; then
    ADMIN_CIDR="${PUBLIC_IP}/32"
  else
    echo "ERROR: Could not detect public IP. Re-run with ADMIN_CIDR='<your-ip>/32' $0" >&2
    exit 1
  fi
fi

SUBNET_ID="$(aws ec2 describe-subnets \
  --region "${AWS_REGION}" \
  --filters "Name=vpc-id,Values=${VPC_ID}" "Name=cidr-block,Values=${SUBNET_CIDR}" \
  --query "Subnets[0].SubnetId" --output text)"

if [[ "${SUBNET_ID}" == "None" || -z "${SUBNET_ID}" ]]; then
  echo "ERROR: Public subnet ${SUBNET_CIDR} not found. Run scripts/01-setup-network.sh first." >&2
  exit 1
fi

authorize_if_missing() {
  local sg_id="$1"; shift
  aws ec2 authorize-security-group-ingress --region "${AWS_REGION}" --group-id "${sg_id}" "$@" >/dev/null 2>&1 || true
}

echo "=== [1/4] Configuring Security Group rules (ADMIN_CIDR=${ADMIN_CIDR}) ==="
# Allow SSH only from operator IP on both instances
authorize_if_missing "${SCANNER_SG_ID}" --protocol tcp --port 22 --cidr "${ADMIN_CIDR}"
authorize_if_missing "${TARGET_SG_ID}"  --protocol tcp --port 22 --cidr "${ADMIN_CIDR}"

# On target-sg: intentionally allow ONLY HTTP (80) & ICMP from scanner-sg
# All other ports stay closed so nmap triggers REJECT records alongside ACCEPT on port 80
authorize_if_missing "${TARGET_SG_ID}" --protocol tcp  --port 80 --source-group "${SCANNER_SG_ID}"
authorize_if_missing "${TARGET_SG_ID}" --protocol icmp --port -1 --source-group "${SCANNER_SG_ID}"

echo "=== [2/4] Ensuring EC2 Key Pair (${KEY_NAME}) ==="
KEY_FILE="${HOME}/${KEY_NAME}.pem"
if ! aws ec2 describe-key-pairs --region "${AWS_REGION}" --key-names "${KEY_NAME}" >/dev/null 2>&1; then
  aws ec2 create-key-pair \
    --region "${AWS_REGION}" \
    --key-name "${KEY_NAME}" \
    --tag-specifications "ResourceType=key-pair,Tags=[{Key=Project,Value=${TAG_PROJECT}},{Key=Owner,Value=${TAG_OWNER}}]" \
    --query "KeyMaterial" --output text > "${KEY_FILE}"
  chmod 400 "${KEY_FILE}"
  echo "Saved private key outside git repo: ${KEY_FILE}"
else
  echo "Key pair ${KEY_NAME} already exists in AWS."
fi

echo "=== [3/4] Resolving latest Amazon Linux 2023 AMI ==="
AMI_ID="$(aws ssm get-parameter \
  --region "${AWS_REGION}" \
  --name "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64" \
  --query "Parameter.Value" --output text)"
echo "Using AMI: ${AMI_ID}"

ensure_instance() {
  local name="$1"
  local sg_id="$2"
  local user_data="$3"

  local existing_id
  existing_id="$(aws ec2 describe-instances \
    --region "${AWS_REGION}" \
    --filters "Name=vpc-id,Values=${VPC_ID}" "Name=tag:Name,Values=${name}" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
    --query "Reservations[0].Instances[0].InstanceId" --output text)"

  if [[ "${existing_id}" != "None" && -n "${existing_id}" ]]; then
    echo "Instance ${name} already exists: ${existing_id}" >&2
    echo "${existing_id}"
    return 0
  fi

  aws ec2 run-instances \
    --region "${AWS_REGION}" \
    --image-id "${AMI_ID}" \
    --instance-type "${INSTANCE_TYPE}" \
    --key-name "${KEY_NAME}" \
    --subnet-id "${SUBNET_ID}" \
    --security-group-ids "${sg_id}" \
    --iam-instance-profile "Name=${INSTANCE_PROFILE_NAME}" \
    --associate-public-ip-address \
    --user-data "${user_data}" \
    --tag-specifications \
      "ResourceType=instance,Tags=[{Key=Name,Value=${name}},{Key=Project,Value=${TAG_PROJECT}},{Key=Owner,Value=${TAG_OWNER}}]" \
      "ResourceType=volume,Tags=[{Key=Name,Value=${name}-root},{Key=Project,Value=${TAG_PROJECT}},{Key=Owner,Value=${TAG_OWNER}}]" \
    --query "Instances[0].InstanceId" --output text
}

TARGET_UD=$'#!/bin/bash\ndnf install -y python3\ncat <<EOF >/etc/systemd/system/target-http.service\n[Unit]\nDescription=Simple HTTP Server on Port 80\nAfter=network.target\n[Service]\nExecStart=/usr/bin/python3 -m http.server 80\nRestart=always\n[Install]\nWantedBy=multi-user.target\nEOF\nsystemctl daemon-reload\nsystemctl enable --now target-http\n'

SCANNER_UD=$'#!/bin/bash\ndnf install -y nmap\n'

echo "=== [4/4] Launching Target-EC2 and Scanner-EC2 ==="
TARGET_ID="$(ensure_instance "Target-EC2" "${TARGET_SG_ID}" "${TARGET_UD}")"
SCANNER_ID="$(ensure_instance "Scanner-EC2" "${SCANNER_SG_ID}" "${SCANNER_UD}")"

aws ec2 wait instance-running --region "${AWS_REGION}" --instance-ids "${TARGET_ID}" "${SCANNER_ID}"

aws ec2 describe-instances \
  --region "${AWS_REGION}" \
  --instance-ids "${TARGET_ID}" "${SCANNER_ID}" \
  --query "Reservations[].Instances[].{Name:Tags[?Key=='Name'].Value|[0],ID:InstanceId,State:State.Name,PrivateIP:PrivateIpAddress,PublicIP:PublicIpAddress}" \
  --output table
