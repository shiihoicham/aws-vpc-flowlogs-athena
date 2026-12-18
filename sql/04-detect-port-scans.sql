-- Detect port scan activity per 1-minute window (high distinct dstport + REJECT spike)

SELECT
  from_unixtime(start - (start % 60)) AS window_utc,
  srcaddr,
  dstaddr,
  COUNT(DISTINCT dstport) AS distinct_dst_ports,
  COUNT(*) AS total_flows,
  SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) AS rejected_flows,
  SUM(CASE WHEN action = 'ACCEPT' THEN 1 ELSE 0 END) AS accepted_flows,
  MIN(dstport) AS min_dst_port,
  MAX(dstport) AS max_dst_port
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
  AND log_status = 'OK'
  AND dstport IS NOT NULL
GROUP BY
  from_unixtime(start - (start % 60)),
  srcaddr,
  dstaddr
HAVING COUNT(DISTINCT dstport) >= 15
ORDER BY distinct_dst_ports DESC, rejected_flows DESC
LIMIT 50;
