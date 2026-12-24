-- Week 3: Separate external Internet scanner noise (e.g. 4.155.238.87) from internal VPC lateral scan

-- Query 1: Overall comparison by traffic origin category
SELECT
  CASE
    WHEN srcaddr LIKE '10.0.%' AND dstaddr LIKE '10.0.%' THEN 'INTERNAL_VPC_TRAFFIC'
    WHEN srcaddr NOT LIKE '10.0.%' AND dstaddr LIKE '10.0.%' THEN 'EXTERNAL_INTERNET_INBOUND'
    WHEN srcaddr LIKE '10.0.%' AND dstaddr NOT LIKE '10.0.%' THEN 'INTERNAL_TO_INTERNET_EGRESS'
    ELSE 'OTHER'
  END AS traffic_scope,
  COUNT(DISTINCT srcaddr) AS unique_sources,
  COUNT(DISTINCT dstport) AS unique_dst_ports,
  COUNT(*) AS total_flows,
  SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) AS rejected_flows,
  SUM(CASE WHEN action = 'ACCEPT' THEN 1 ELSE 0 END) AS accepted_flows,
  ROUND(100.0 * SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) / COUNT(*), 2) AS reject_rate_pct,
  SUM(bytes) AS total_bytes
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
  AND day = '17'
  AND log_status = 'OK'
GROUP BY
  CASE
    WHEN srcaddr LIKE '10.0.%' AND dstaddr LIKE '10.0.%' THEN 'INTERNAL_VPC_TRAFFIC'
    WHEN srcaddr NOT LIKE '10.0.%' AND dstaddr LIKE '10.0.%' THEN 'EXTERNAL_INTERNET_INBOUND'
    WHEN srcaddr LIKE '10.0.%' AND dstaddr NOT LIKE '10.0.%' THEN 'INTERNAL_TO_INTERNET_EGRESS'
    ELSE 'OTHER'
  END
ORDER BY total_flows DESC;

-- Query 2: External Internet scanners hitting VPC instances (isolating 4.155.238.87 and background noise)
SELECT
  srcaddr AS external_src_ip,
  dstaddr AS target_private_ip,
  COUNT(DISTINCT dstport) AS distinct_dst_ports,
  COUNT(*) AS total_flows,
  SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) AS rejected_flows,
  SUM(CASE WHEN action = 'ACCEPT' THEN 1 ELSE 0 END) AS accepted_flows,
  MIN(dstport) AS min_dst_port,
  MAX(dstport) AS max_dst_port
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
  AND day = '17'
  AND log_status = 'OK'
  AND srcaddr NOT LIKE '10.0.%'
  AND dstaddr LIKE '10.0.%'
  AND dstport IS NOT NULL
GROUP BY srcaddr, dstaddr
HAVING COUNT(DISTINCT dstport) >= 3 OR SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) >= 3
ORDER BY distinct_dst_ports DESC, rejected_flows DESC
LIMIT 30;

-- Query 3: Internal horizontal/lateral port scans inside 10.0.0.0/16 (isolating Scanner-EC2 -> Target-EC2)
SELECT
  srcaddr AS internal_src_ip,
  dstaddr AS internal_dst_ip,
  COUNT(DISTINCT dstport) AS distinct_dst_ports,
  COUNT(*) AS total_flows,
  SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) AS rejected_flows,
  SUM(CASE WHEN action = 'ACCEPT' THEN 1 ELSE 0 END) AS accepted_flows,
  ROUND(100.0 * SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) / COUNT(*), 2) AS reject_rate_pct,
  MIN(dstport) AS min_dst_port,
  MAX(dstport) AS max_dst_port
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
  AND day = '17'
  AND log_status = 'OK'
  AND srcaddr LIKE '10.0.%'
  AND dstaddr LIKE '10.0.%'
  AND dstport IS NOT NULL
GROUP BY srcaddr, dstaddr
HAVING COUNT(DISTINCT dstport) >= 10
ORDER BY distinct_dst_ports DESC, rejected_flows DESC;
