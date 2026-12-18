-- Summarize overall traffic actions, protocols, and internal VPC pairs

-- Query 1: Traffic breakdown by action, protocol, and flow direction
SELECT
  action,
  CASE protocol
    WHEN 6 THEN 'TCP (6)'
    WHEN 17 THEN 'UDP (17)'
    WHEN 1 THEN 'ICMP (1)'
    ELSE CAST(protocol AS varchar)
  END AS protocol_name,
  flow_direction,
  COUNT(*) AS record_count,
  SUM(packets) AS total_packets,
  SUM(bytes) AS total_bytes
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
  AND log_status = 'OK'
GROUP BY action, protocol, flow_direction
ORDER BY record_count DESC;

-- Query 2: Top internal VPC communication pairs (10.0.0.0/16)
SELECT
  srcaddr,
  dstaddr,
  action,
  COUNT(*) AS flows,
  COUNT(DISTINCT dstport) AS unique_dst_ports,
  SUM(bytes) AS total_bytes
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
  AND srcaddr LIKE '10.0.%'
  AND dstaddr LIKE '10.0.%'
GROUP BY srcaddr, dstaddr, action
ORDER BY flows DESC, unique_dst_ports DESC;
