-- Week 3: Per-minute traffic volume spikes, REJECT ratio timeline, and Target-EC2 inbound summary

-- Query 1: 1-minute timeline showing burst scan spike vs baseline minutes
SELECT
  from_unixtime(start - (start % 60)) AS window_utc,
  COUNT(*) AS total_flows,
  SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) AS rejected_flows,
  SUM(CASE WHEN action = 'ACCEPT' THEN 1 ELSE 0 END) AS accepted_flows,
  ROUND(100.0 * SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) / COUNT(*), 2) AS reject_rate_pct,
  COUNT(DISTINCT dstport) AS distinct_dst_ports,
  SUM(packets) AS total_packets,
  SUM(bytes) AS total_bytes
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
  AND day = '17'
  AND log_status = 'OK'
GROUP BY from_unixtime(start - (start % 60))
ORDER BY window_utc ASC;

-- Query 2: Target-EC2 (10.0.12.117) inbound traffic breakdown separating HTTP (80 ACCEPT) vs scanned closed ports
SELECT
  CASE
    WHEN dstport = 80 THEN 'HTTP_80_SERVICE'
    WHEN dstport IS NULL THEN 'ICMP_OR_NO_PORT'
    ELSE 'OTHER_SCANNED_PORTS'
  END AS port_group,
  protocol,
  action,
  COUNT(*) AS flow_count,
  COUNT(DISTINCT dstport) AS unique_ports,
  SUM(packets) AS total_packets,
  SUM(bytes) AS total_bytes
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
  AND day = '17'
  AND log_status = 'OK'
  AND dstaddr = '10.0.12.117'
  AND flow_direction = 'ingress'
GROUP BY
  CASE
    WHEN dstport = 80 THEN 'HTTP_80_SERVICE'
    WHEN dstport IS NULL THEN 'ICMP_OR_NO_PORT'
    ELSE 'OTHER_SCANNED_PORTS'
  END,
  protocol,
  action
ORDER BY flow_count DESC;
