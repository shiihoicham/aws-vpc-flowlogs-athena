-- Week 4: Verify v_port_scan_alerts and v_external_scanners across Week 2/3 baseline (2026-12-17) and Week 4 runs (2027-01)

-- Query 1: All port scan and SSH brute-force alerts from v_port_scan_alerts
SELECT
  year,
  month,
  day,
  window_5m_utc,
  srcaddr,
  dstaddr,
  alert_type,
  distinct_dst_ports,
  total_flows,
  rejected_flows,
  accepted_flows,
  syn_only_flows,
  ssh_probe_flows,
  ssh_rejected_flows,
  reject_rate_pct,
  min_dst_port,
  max_dst_port
FROM vpc_flowlogs_db.v_port_scan_alerts
WHERE (year = '2026' AND month = '12' AND day = '17')
   OR (year = '2027' AND month = '01')
ORDER BY window_5m_utc DESC, distinct_dst_ports DESC;

-- Query 2: External Internet scanners isolated via v_external_scanners
SELECT
  year,
  month,
  day,
  external_src_ip,
  target_private_ip,
  distinct_dst_ports,
  total_flows,
  rejected_flows,
  accepted_flows,
  ssh_attempts,
  reject_rate_pct,
  min_dst_port,
  max_dst_port
FROM vpc_flowlogs_db.v_external_scanners
WHERE (year = '2026' AND month = '12' AND day = '17')
   OR (year = '2027' AND month = '01')
ORDER BY rejected_flows DESC, distinct_dst_ports DESC
LIMIT 30;

-- Query 3: Week 4 1-minute timeline for slow scan (nmap -T2) and SSH port 22 probes (2027-01)
SELECT
  from_unixtime(start - (start % 60)) AS window_utc,
  srcaddr,
  dstaddr,
  COUNT(*) AS total_flows,
  SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) AS rejected_flows,
  SUM(CASE WHEN dstport = 22 THEN 1 ELSE 0 END) AS ssh_port22_flows,
  COUNT(DISTINCT dstport) AS distinct_dst_ports
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year = '2027'
  AND month = '01'
  AND log_status = 'OK'
  AND srcaddr LIKE '10.0.%'
  AND dstaddr LIKE '10.0.%'
GROUP BY
  from_unixtime(start - (start % 60)),
  srcaddr,
  dstaddr
ORDER BY window_utc ASC;
