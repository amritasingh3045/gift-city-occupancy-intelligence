-- GIFT City | Run the entire script after reviewing the audit.
-- Read-only. Percentages use units as weights. Names and zones use current master data.
USE GIFT_City_Intelligence;
GO
DECLARE @current uniqueidentifier, @prior uniqueidentifier;

;WITH runs AS (
    SELECT l.run_id, ROW_NUMBER() OVER (ORDER BY l.started_at_utc DESC, l.run_id DESC) AS rn
    FROM raw.api_run_log l
    WHERE l.source_name = 'BUILDINGS' AND l.run_status = 'SUCCESS'
      AND EXISTS (SELECT 1 FROM staging.occupancy_snapshots s WHERE s.run_id = l.run_id)
)
SELECT @current = (SELECT run_id FROM runs WHERE rn = 1),
       @prior   = (SELECT run_id FROM runs WHERE rn = 2);

IF @prior IS NULL
    THROW 50001, 'Two successful staged building runs are required.', 1;

-- 1. Compare all buildings with the same set of IDs present in both runs.
-- The latter still allows changes in reported capacity within each building.
;WITH pair AS (
    SELECT s.*, COUNT(*) OVER (PARTITION BY building_id) AS appearances
    FROM staging.occupancy_snapshots s WHERE run_id IN (@prior,@current)
), totals AS (
    SELECT p.run_id, MAX(p.snapshot_at_utc) AS snapshot_utc, k.cohort,
           COUNT(*) AS buildings, SUM(p.total_units) AS capacity,
           SUM(p.occupied_units) AS occupied, SUM(p.vacant_units) AS vacant,
           100.0 * SUM(p.occupied_units) / NULLIF(SUM(p.total_units),0) AS rate
    FROM pair p CROSS JOIN (VALUES ('All buildings'),('Common buildings')) k(cohort)
    WHERE k.cohort = 'All buildings' OR p.appearances = 2
    GROUP BY p.run_id,k.cohort
)
SELECT cohort, snapshot_utc, buildings, capacity, occupied, vacant,
       CAST(rate AS decimal(9,2)) AS occupancy_pct,
       CAST(rate - LAG(rate) OVER (PARTITION BY cohort ORDER BY snapshot_utc,run_id)
            AS decimal(9,2)) AS change_pp
FROM totals ORDER BY cohort,snapshot_utc,run_id;

-- 2. Attribute changes. A missing ID contributes zero only on the absent side.
-- First appearance does not establish when a building opened.
;WITH p AS (SELECT * FROM staging.occupancy_snapshots WHERE run_id = @prior),
      c AS (SELECT * FROM staging.occupancy_snapshots WHERE run_id = @current)
SELECT b.building_name, b.building_zone,
       CASE WHEN p.building_id IS NULL THEN 'Added'
            WHEN c.building_id IS NULL THEN 'Missing'
            WHEN p.total_units <> c.total_units THEN 'Capacity changed'
            ELSE 'Occupancy changed' END AS movement,
       p.total_units AS prior_units, c.total_units AS current_units,
       ISNULL(c.total_units,0)-ISNULL(p.total_units,0) AS capacity_change,
       ISNULL(c.occupied_units,0)-ISNULL(p.occupied_units,0) AS occupied_change,
       ISNULL(c.vacant_units,0)-ISNULL(p.vacant_units,0) AS vacancy_change
FROM p FULL OUTER JOIN c ON p.building_id = c.building_id
LEFT JOIN staging.buildings b ON b.building_id = COALESCE(c.building_id,p.building_id)
WHERE p.building_id IS NULL OR c.building_id IS NULL
   OR p.total_units <> c.total_units OR p.occupied_units <> c.occupied_units
   OR p.vacant_units <> c.vacant_units
ORDER BY capacity_change DESC,b.building_name;

-- 3. Which buildings account for most of the latest vacancy?
SELECT b.building_name,b.building_zone,s.vacant_units,
       CAST(100.0*s.vacant_units / NULLIF(SUM(s.vacant_units) OVER (),0)
            AS decimal(9,2)) AS vacancy_share_pct,
       CAST(100.0*SUM(s.vacant_units) OVER (
           ORDER BY s.vacant_units DESC,s.building_id ROWS UNBOUNDED PRECEDING)
           / NULLIF(SUM(s.vacant_units) OVER (),0) AS decimal(9,2)) AS cumulative_pct
FROM staging.occupancy_snapshots s
JOIN staging.buildings b ON b.building_id=s.building_id
WHERE s.run_id=@current AND s.vacant_units>0
ORDER BY s.vacant_units DESC,s.building_id;
GO
