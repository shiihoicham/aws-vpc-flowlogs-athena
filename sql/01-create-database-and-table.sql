-- Run Statement 1 first, then Statement 2 in Amazon Athena Query Editor
-- Set Athena Query Result Location to: s3://vpc-flowlogs-athena-24110093-us-east-1/athena-results/

-- Statement 1: Create Glue Database
CREATE DATABASE IF NOT EXISTS vpc_flowlogs_db
COMMENT 'Database for analyzing VPC Flow Logs Parquet data with Partition Projection';

-- Statement 2: Create External Table matching 23-field Parquet Custom Format + Hive-compatible S3 prefixes
CREATE EXTERNAL TABLE IF NOT EXISTS vpc_flowlogs_db.vpc_flowlogs_parquet (
  version int,
  account_id string,
  interface_id string,
  srcaddr string,
  dstaddr string,
  srcport int,
  dstport int,
  protocol bigint,
  packets bigint,
  bytes bigint,
  start bigint,
  `end` bigint,
  action string,
  log_status string,
  vpc_id string,
  subnet_id string,
  instance_id string,
  tcp_flags int,
  type string,
  pkt_srcaddr string,
  pkt_dstaddr string,
  flow_direction string,
  traffic_path int
)
PARTITIONED BY (
  year string,
  month string,
  day string,
  hour string
)
ROW FORMAT SERDE 'org.apache.hadoop.hive.ql.io.parquet.serde.ParquetHiveSerDe'
STORED AS INPUTFORMAT 'org.apache.hadoop.hive.ql.io.parquet.MapredParquetInputFormat'
OUTPUTFORMAT 'org.apache.hadoop.hive.ql.io.parquet.MapredParquetOutputFormat'
LOCATION 's3://vpc-flowlogs-athena-24110093-us-east-1/flow-logs/AWSLogs/aws-account-id=526347969020/aws-service=vpcflowlogs/aws-region=us-east-1/'
TBLPROPERTIES (
  'projection.enabled' = 'true',
  'projection.year.type' = 'integer',
  'projection.year.range' = '2026,2027',
  'projection.month.type' = 'integer',
  'projection.month.range' = '1,12',
  'projection.month.digits' = '2',
  'projection.day.type' = 'integer',
  'projection.day.range' = '1,31',
  'projection.day.digits' = '2',
  'projection.hour.type' = 'integer',
  'projection.hour.range' = '0,23',
  'projection.hour.digits' = '2',
  'storage.location.template' = 's3://vpc-flowlogs-athena-24110093-us-east-1/flow-logs/AWSLogs/aws-account-id=526347969020/aws-service=vpcflowlogs/aws-region=us-east-1/year=${year}/month=${month}/day=${day}/hour=${hour}'
);
