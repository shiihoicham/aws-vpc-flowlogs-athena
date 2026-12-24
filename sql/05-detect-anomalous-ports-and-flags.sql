-- Week 3: Refined detection of sensitive port probes and TCP SYN-only / flag anomalies

-- Query 1: Probing on common sensitive service ports (day=17 dataset)
SELECT
  srcaddr,
  dstaddr,
  dstport,
  action,
  COUNT(*) AS attempt_count,
  SUM(packets) AS total_packets,
  SUM(bytes) AS total_bytes
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
  AND day = '17'
  AND log_status = 'OK'
  AND dstport IN (21, 22, 23, 25, 53, 80, 110, 139, 443, 445, 1433, 3306, 3389, 5432, 6379, 8080, 8443)
GROUP BY srcaddr, dstaddr, dstport, action
ORDER BY attempt_count DESC, dstport ASC;

-- Query 2: TCP SYN without ACK (typical of nmap -sS half-open stealth scan)
SELECT
  from_unixtime(start - (start % 60)) AS window_utc,
  srcaddr,
  dstaddr,
  action,
  COUNT(*) AS syn_only_flows,
  COUNT(DISTINCT dstport) AS unique_ports_probed,
  MIN(dstport) AS min_dst_port,
  MAX(dstport) AS max_dst_port
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
  AND day = '17'
  AND log_status = 'OK'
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

-- Query 3: TCP flag distribution across top scanning pairs
SELECT
  srcaddr,
  dstaddr,
  action,
  tcp_flags,
  CASE
    WHEN tcp_flags = 2 THEN 'SYN-only (2)'
    WHEN tcp_flags = 18 THEN 'SYN+ACK (18)'
    WHEN tcp_flags = 16 THEN 'ACK (16)'
    WHEN tcp_flags = 20 THEN 'RST+ACK (20)'
    WHEN tcp_flags = 4 THEN 'RST (4)'
    WHEN tcp_flags = 17 THEN 'FIN+ACK (17)'
    WHEN tcp_flags = 19 THEN 'SYN+FIN+ACK (19)'
    ELSE CONCAT('OTHER (', CAST(tcp_flags AS varchar), ')')
  END AS flag_meaning,
  COUNT(*) AS flows,
  COUNT(DISTINCT dstport) AS distinct_dst_ports
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2026'
  AND month = '12'
  AND day = '17'
  AND log_status = 'OK'
  AND protocol = 6
  AND tcp_flags IS NOT NULL
GROUP BY srcaddr, dstaddr, action, tcp_flags
ORDER BY flows DESC
LIMIT 30;
