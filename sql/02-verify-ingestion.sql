-- Verify VPC Flow Logs delivery into S3 and Partition Projection resolution
-- Note: Partition folders use UTC time. Adjust year/month/day filters if needed.

-- Query 1: Count records per hourly UTC partition
SELECT
  year,
  month,
  day,
  hour,
  log_status,
  COUNT(*) AS flow_records
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
GROUP BY year, month, day, hour, log_status
ORDER BY year DESC, month DESC, day DESC, hour DESC;

-- Query 2: Preview 25 recent flow records in flowlogs-lab-vpc
SELECT
  from_unixtime(start) AS start_utc,
  srcaddr,
  dstaddr,
  srcport,
  dstport,
  protocol,
  action,
  tcp_flags,
  packets,
  bytes,
  flow_direction,
  instance_id
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
ORDER BY start DESC
LIMIT 25;
