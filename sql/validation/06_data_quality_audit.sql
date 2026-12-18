-- GIFT City | Read-only audit after manual staging. Review exceptions before analysis.
USE GIFT_City_Intelligence;
GO
-- 1. Every expected source must appear. Review each run independently.
;WITH counts AS (
    SELECT run_id, source_name, COUNT_BIG(*) AS stored
    FROM raw.api_records GROUP BY run_id,source_name
)
SELECT e.source_name,l.started_at_utc,l.run_status,l.http_status,
       l.records_received,l.records_inserted,ISNULL(c.stored,0) AS stored,
       CASE WHEN l.run_id IS NULL THEN 'NO RUN'
            WHEN l.run_status <> 'SUCCESS' OR l.finished_at_utc IS NULL
              OR ISNULL(l.http_status,0) NOT BETWEEN 200 AND 299 THEN 'CHECK RUN'
            WHEN ISNULL(l.records_received,-1) <> ISNULL(c.stored,0)
              OR ISNULL(l.records_inserted,-1) <> ISNULL(c.stored,0) THEN 'COUNT MISMATCH'
            WHEN ISNULL(c.stored,0)=0 THEN 'EMPTY'
            WHEN l.api_reported_total <> c.stored THEN 'CHECK API TOTAL'
            ELSE 'PASS' END AS audit_result
FROM (VALUES ('BUILDINGS'),('EVENTS'),('NEWS')) e(source_name)
LEFT JOIN raw.api_run_log l ON l.source_name=e.source_name
LEFT JOIN counts c ON c.run_id=l.run_id AND c.source_name=l.source_name
ORDER BY l.started_at_utc DESC,e.source_name;

-- 2. Trace every successful building payload to a snapshot and vice versa.
-- Zero exceptions expected. A missing staged run may mean staging was skipped.
;WITH src AS (
    SELECT r.run_id,r.source_record_id,r.payload_sha256,l.started_at_utc
    FROM raw.api_records r JOIN raw.api_run_log l ON l.run_id=r.run_id
    WHERE r.source_name='BUILDINGS' AND l.source_name='BUILDINGS' AND l.run_status='SUCCESS'
)
SELECT COALESCE(s.run_id,r.run_id) AS run_id, COALESCE(s.building_id,r.source_record_id) AS building_id,
       CASE WHEN r.run_id IS NULL THEN 'No successful raw record'
            WHEN s.run_id IS NULL THEN 'Missing snapshot'
            WHEN r.payload_sha256<>s.payload_sha256 THEN 'Hash mismatch'
            ELSE 'Timestamp mismatch' END AS issue
FROM src r FULL OUTER JOIN staging.occupancy_snapshots s
  ON s.run_id=r.run_id AND s.building_id=r.source_record_id
WHERE r.run_id IS NULL OR s.run_id IS NULL OR r.payload_sha256<>s.payload_sha256
   OR s.snapshot_at_utc<>r.started_at_utc;

-- 3. Unit and rate exceptions. Allow 0.5 percentage points for whole-percent reporting.
SELECT s.snapshot_at_utc,b.building_name,s.building_id,s.total_units,s.occupied_units,
       s.vacant_units,s.reported_occupancy_pct,s.calculated_occupancy_pct,checks.issue
FROM staging.occupancy_snapshots s
LEFT JOIN staging.buildings b ON b.building_id=s.building_id
CROSS APPLY (VALUES
 (CASE WHEN ISNULL(s.total_units,0)<=0 OR ISNULL(s.occupied_units,-1)<0
       OR ISNULL(s.vacant_units,-1)<0 THEN 'Invalid or missing units' END),
 (CASE WHEN CAST(s.occupied_units AS bigint)+s.vacant_units<>s.total_units
       THEN 'Units do not balance' END),
 (CASE WHEN ISNULL(s.reported_occupancy_pct,-1) NOT BETWEEN 0 AND 100
       OR ISNULL(s.calculated_occupancy_pct,-1) NOT BETWEEN 0 AND 100
       THEN 'Invalid or missing rate' END),
 (CASE WHEN ABS(s.reported_occupancy_pct-s.calculated_occupancy_pct)>0.5
       THEN 'Rate difference above tolerance' END)
) checks(issue)
WHERE checks.issue IS NOT NULL ORDER BY s.snapshot_at_utc,s.building_id;

-- 4. The primary key prevents repeats within a run. Check across runs at the same instant.
SELECT building_id,snapshot_at_utc,COUNT(*) AS occurrences
FROM staging.occupancy_snapshots GROUP BY building_id,snapshot_at_utc HAVING COUNT(*)>1;
GO
