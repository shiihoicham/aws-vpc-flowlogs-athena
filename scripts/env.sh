#!/usr/bin/env bash
# Shared Week 1/2 resource identifiers for AWS Academy Learner Lab (us-east-1)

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
export INSTANCE_PROFILE_NAME="LabInstanceProfile"
export KEY_NAME="flowlogs-lab-key"

export TAG_PROJECT="VPC-FlowLogs-Athena"
export TAG_OWNER="24110093"
