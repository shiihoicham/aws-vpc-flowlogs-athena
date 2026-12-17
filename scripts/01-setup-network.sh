#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/env.sh"

echo "=== [1/4] Checking existing public subnet in ${VPC_ID} ==="
SUBNET_ID="$(aws ec2 describe-subnets \
  --region "${AWS_REGION}" \
  --filters "Name=vpc-id,Values=${VPC_ID}" "Name=cidr-block,Values=${SUBNET_CIDR}" \
  --query "Subnets[0].SubnetId" --output text)"

if [[ "${SUBNET_ID}" == "None" || -z "${SUBNET_ID}" ]]; then
  SUBNET_ID="$(aws ec2 create-subnet \
    --region "${AWS_REGION}" \
    --vpc-id "${VPC_ID}" \
    --cidr-block "${SUBNET_CIDR}" \
    --availability-zone "${SUBNET_AZ}" \
    --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=flowlogs-public-subnet},{Key=Project,Value=${TAG_PROJECT}},{Key=Owner,Value=${TAG_OWNER}}]" \
    --query "Subnet.SubnetId" --output text)"
  echo "Created subnet: ${SUBNET_ID}"
else
  echo "Reusing existing subnet: ${SUBNET_ID}"
fi

aws ec2 modify-subnet-attribute \
  --region "${AWS_REGION}" \
  --subnet-id "${SUBNET_ID}" \
  --map-public-ip-on-launch

echo "=== [2/4] Checking Internet Gateway ==="
IGW_ID="$(aws ec2 describe-internet-gateways \
  --region "${AWS_REGION}" \
  --filters "Name=attachment.vpc-id,Values=${VPC_ID}" \
  --query "InternetGateways[0].InternetGatewayId" --output text)"

if [[ "${IGW_ID}" == "None" || -z "${IGW_ID}" ]]; then
  IGW_ID="$(aws ec2 create-internet-gateway \
    --region "${AWS_REGION}" \
    --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=flowlogs-igw},{Key=Project,Value=${TAG_PROJECT}},{Key=Owner,Value=${TAG_OWNER}}]" \
    --query "InternetGateway.InternetGatewayId" --output text)"
  aws ec2 attach-internet-gateway \
    --region "${AWS_REGION}" \
    --internet-gateway-id "${IGW_ID}" \
    --vpc-id "${VPC_ID}"
  echo "Created & attached IGW: ${IGW_ID}"
else
  echo "Reusing existing IGW: ${IGW_ID}"
fi

echo "=== [3/4] Checking Public Route Table ==="
RTB_ID="$(aws ec2 describe-route-tables \
  --region "${AWS_REGION}" \
  --filters "Name=vpc-id,Values=${VPC_ID}" "Name=tag:Name,Values=flowlogs-public-rtb" \
  --query "RouteTables[0].RouteTableId" --output text)"

if [[ "${RTB_ID}" == "None" || -z "${RTB_ID}" ]]; then
  RTB_ID="$(aws ec2 create-route-table \
    --region "${AWS_REGION}" \
    --vpc-id "${VPC_ID}" \
    --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=flowlogs-public-rtb},{Key=Project,Value=${TAG_PROJECT}},{Key=Owner,Value=${TAG_OWNER}}]" \
    --query "RouteTable.RouteTableId" --output text)"
  echo "Created route table: ${RTB_ID}"
else
  echo "Reusing existing route table: ${RTB_ID}"
fi

aws ec2 create-route \
  --region "${AWS_REGION}" \
  --route-table-id "${RTB_ID}" \
  --destination-cidr-block "0.0.0.0/0" \
  --gateway-id "${IGW_ID}" >/dev/null 2>&1 || true

ASSOC_ID="$(aws ec2 describe-route-tables \
  --region "${AWS_REGION}" \
  --route-table-ids "${RTB_ID}" \
  --query "RouteTables[0].Associations[?SubnetId=='${SUBNET_ID}'].RouteTableAssociationId | [0]" \
  --output text)"

if [[ "${ASSOC_ID}" == "None" || -z "${ASSOC_ID}" ]]; then
  aws ec2 associate-route-table \
    --region "${AWS_REGION}" \
    --subnet-id "${SUBNET_ID}" \
    --route-table-id "${RTB_ID}" >/dev/null
fi

echo "=== [4/4] Network Summary ==="
echo "VPC_ID=${VPC_ID}"
echo "SUBNET_ID=${SUBNET_ID}"
echo "IGW_ID=${IGW_ID}"
echo "RTB_ID=${RTB_ID}"
