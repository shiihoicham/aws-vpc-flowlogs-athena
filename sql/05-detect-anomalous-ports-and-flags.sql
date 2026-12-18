-- Detect sensitive port probes and half-open SYN scan anomalies

-- Query 1: Probing on common sensitive service ports
SELECT
  srcaddr,
  dstaddr,
  dstport,
  action,
  COUNT(*) AS attempt_count,
  SUM(packets) AS total_packets
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
  AND dstport IN (21, 22, 23, 25, 53, 80, 110, 139, 443, 445, 1433, 3306, 3389, 5432, 6379, 8080, 8443)
GROUP BY srcaddr, dstaddr, dstport, action
ORDER BY attempt_count DESC, dstport ASC;

-- Query 2: TCP SYN without ACK (typical of nmap -sS stealth scan)
SELECT
  from_unixtime(start - (start % 60)) AS window_utc,
  srcaddr,
  dstaddr,
  action,
  COUNT(*) AS syn_only_flows,
  COUNT(DISTINCT dstport) AS unique_ports_probed
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
  AND protocol = 6
  AND tcp_flags IS NOT NULL
  AND bitwise_and(tcp_flags, 2) = 2
  AND bitwise_and(tcp_flags, 16) = 0
GROUP BY
  from_unixtime(start - (start % 60)),
  srcaddr,
  dstaddr,
  action
HAVING COUNT(DISTINCT dstport) >= 10
ORDER BY unique_ports_probed DESC, syn_only_flows DESC;
