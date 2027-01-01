-- Week 4: Reusable Athena Views for Port Scan / SSH Brute-Force Alerts and External Scanner Isolation
-- Database: vpc_flowlogs_db (Partition Projection spans year 2026..2027)

-- View 1: Port scan & SSH brute-force alerts aggregated in 5-minute windows (catches both T4 burst and T2 slow scans)
CREATE OR REPLACE VIEW vpc_flowlogs_db.v_port_scan_alerts AS
SELECT
  year,
  month,
  day,
  from_unixtime(start - (start % 300)) AS window_5m_utc,
  srcaddr,
  dstaddr,
  COUNT(DISTINCT dstport) AS distinct_dst_ports,
  COUNT(*) AS total_flows,
  SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) AS rejected_flows,
  SUM(CASE WHEN action = 'ACCEPT' THEN 1 ELSE 0 END) AS accepted_flows,
  SUM(
    CASE
      WHEN protocol = 6
        AND tcp_flags IS NOT NULL
        AND bitwise_and(tcp_flags, 2) = 2
        AND bitwise_and(tcp_flags, 16) = 0
      THEN 1 ELSE 0
    END
  ) AS syn_only_flows,
  SUM(CASE WHEN dstport = 22 AND protocol = 6 THEN 1 ELSE 0 END) AS ssh_probe_flows,
  SUM(CASE WHEN dstport = 22 AND protocol = 6 AND action = 'REJECT' THEN 1 ELSE 0 END) AS ssh_rejected_flows,
  ROUND(100.0 * SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) / COUNT(*), 2) AS reject_rate_pct,
  MIN(dstport) AS min_dst_port,
  MAX(dstport) AS max_dst_port,
  CASE
    WHEN COUNT(DISTINCT dstport) >= 100 AND SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) >= 50
      THEN 'BURST_OR_BROAD_PORT_SCAN'
    WHEN COUNT(DISTINCT dstport) >= 15
      THEN 'SLOW_OR_TARGETED_PORT_SCAN'
    WHEN SUM(CASE WHEN dstport = 22 AND protocol = 6 THEN 1 ELSE 0 END) >= 15
      THEN 'SSH_BRUTE_FORCE_PROBE'
    ELSE 'SUSPICIOUS_PROBING'
  END AS alert_type
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year IN ('2026', '2027')
  AND log_status = 'OK'
  AND dstport IS NOT NULL
GROUP BY
  year,
  month,
  day,
  from_unixtime(start - (start % 300)),
  srcaddr,
  dstaddr
HAVING COUNT(DISTINCT dstport) >= 15
   OR SUM(CASE WHEN dstport = 22 AND protocol = 6 THEN 1 ELSE 0 END) >= 15;

-- View 2: External Internet scanners targeting VPC instances (filters out valid CDN/repo return traffic with 0 REJECT)
CREATE OR REPLACE VIEW vpc_flowlogs_db.v_external_scanners AS
SELECT
  year,
  month,
  day,
  srcaddr AS external_src_ip,
  dstaddr AS target_private_ip,
  COUNT(DISTINCT dstport) AS distinct_dst_ports,
  COUNT(*) AS total_flows,
  SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) AS rejected_flows,
  SUM(CASE WHEN action = 'ACCEPT' THEN 1 ELSE 0 END) AS accepted_flows,
  SUM(CASE WHEN dstport = 22 THEN 1 ELSE 0 END) AS ssh_attempts,
  ROUND(100.0 * SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) / COUNT(*), 2) AS reject_rate_pct,
  MIN(dstport) AS min_dst_port,
  MAX(dstport) AS max_dst_port
FROM vpc_flowlogs_db.vpc_flowlogs_parquet
WHERE year IN ('2026', '2027')
  AND log_status = 'OK'
  AND srcaddr NOT LIKE '10.0.%'
  AND dstaddr LIKE '10.0.%'
  AND dstport IS NOT NULL
GROUP BY
  year,
  month,
  day,
  srcaddr,
  dstaddr
HAVING SUM(CASE WHEN action = 'REJECT' THEN 1 ELSE 0 END) >= 3;
