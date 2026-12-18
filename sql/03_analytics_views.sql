/* GIFT City Phase 3 | Power BI-friendly analytics views */
USE GIFT_City_Intelligence;
GO
CREATE OR ALTER VIEW analytics.vw_latest_building_occupancy AS
WITH latest_run AS (
 SELECT TOP (1) run_id,started_at_utc FROM raw.api_run_log
 WHERE source_name=N'BUILDINGS' AND run_status='SUCCESS'
 ORDER BY started_at_utc DESC,run_id DESC
)
SELECT b.building_id,b.building_name,b.developer_id,b.developer_name,b.building_zone,
 b.building_type,b.development_status,b.building_address,b.is_active,
 o.snapshot_at_utc,o.total_units,o.occupied_units,o.vacant_units,o.available_units,
 o.reported_occupancy_pct,o.calculated_occupancy_pct,
 CASE WHEN o.total_units IS NULL OR o.total_units<=0 OR o.occupied_units IS NULL
 THEN NULL ELSE CONVERT(DECIMAL(9,2),100.0*o.occupied_units/o.total_units) END AS occupancy_pct,
 CASE WHEN o.total_units IS NULL OR o.occupied_units IS NULL THEN NULL
 ELSE o.total_units-o.occupied_units END AS unoccupied_units
FROM latest_run r JOIN staging.occupancy_snapshots o ON r.run_id=o.run_id
JOIN staging.buildings b ON b.building_id=o.building_id;
GO
CREATE OR ALTER VIEW analytics.vw_zone_performance AS
SELECT COALESCE(building_zone,N'UNKNOWN') AS building_zone,
 COUNT(*) AS building_count,
 SUM(CONVERT(BIGINT,total_units)) AS total_units,
 SUM(CONVERT(BIGINT,occupied_units)) AS occupied_units,
 SUM(CONVERT(BIGINT,vacant_units)) AS vacant_units,
 SUM(CONVERT(BIGINT,available_units)) AS available_units,
 CONVERT(DECIMAL(9,2),100.0*SUM(CONVERT(BIGINT,occupied_units))/NULLIF(SUM(CONVERT(BIGINT,total_units)),0)) AS weighted_occupancy_pct
FROM analytics.vw_latest_building_occupancy
GROUP BY COALESCE(building_zone,N'UNKNOWN');
GO
CREATE OR ALTER VIEW analytics.vw_developer_performance AS
SELECT COALESCE(developer_name,N'UNKNOWN') AS developer_name,
 COUNT(*) AS building_count,
 SUM(CONVERT(BIGINT,total_units)) AS total_units,
 SUM(CONVERT(BIGINT,occupied_units)) AS occupied_units,
 SUM(CONVERT(BIGINT,vacant_units)) AS vacant_units,
 CONVERT(DECIMAL(9,2),100.0*SUM(CONVERT(BIGINT,occupied_units))/NULLIF(SUM(CONVERT(BIGINT,total_units)),0)) AS weighted_occupancy_pct
FROM analytics.vw_latest_building_occupancy
GROUP BY COALESCE(developer_name,N'UNKNOWN');
GO
CREATE OR ALTER VIEW analytics.vw_occupancy_snapshot_trends AS
/* These are extraction snapshots, not proof of daily market changes. */
WITH rollup AS (
 SELECT o.run_id,o.snapshot_at_utc,COUNT(*) AS building_count,
 SUM(CONVERT(BIGINT,o.total_units)) AS total_units,
 SUM(CONVERT(BIGINT,o.occupied_units)) AS occupied_units,
 SUM(CONVERT(BIGINT,o.vacant_units)) AS vacant_units
 FROM staging.occupancy_snapshots o JOIN raw.api_run_log l ON o.run_id=l.run_id
 WHERE l.run_status='SUCCESS' AND l.source_name=N'BUILDINGS'
 GROUP BY o.run_id,o.snapshot_at_utc
)
SELECT run_id,snapshot_at_utc,building_count,total_units,occupied_units,vacant_units,
 CONVERT(DECIMAL(9,2),100.0*occupied_units/NULLIF(total_units,0)) AS weighted_occupancy_pct,
 LAG(occupied_units) OVER (ORDER BY snapshot_at_utc,run_id) AS previous_occupied_units,
 occupied_units-LAG(occupied_units) OVER (ORDER BY snapshot_at_utc,run_id) AS change_in_occupied_units,
 LAG(building_count) OVER (ORDER BY snapshot_at_utc,run_id) AS previous_building_count
FROM rollup;
GO
CREATE OR ALTER VIEW analytics.vw_content_activity AS
SELECT N'EVENTS' AS content_type,event_id AS content_id,title,event_date AS activity_date,
 created_at,updated_at,is_active
FROM staging.events
UNION ALL
SELECT N'NEWS',news_id,title,news_date,created_at,updated_at,is_active
FROM staging.news;
GO
CREATE OR ALTER VIEW analytics.vw_monthly_content_activity AS
SELECT content_type, YEAR(activity_date) AS activity_year,MONTH(activity_date) AS activity_month,
 COUNT(*) AS record_count
FROM analytics.vw_content_activity
WHERE activity_date IS NOT NULL
GROUP BY content_type,YEAR(activity_date),MONTH(activity_date);
GO
SELECT * FROM analytics.vw_zone_performance ORDER BY building_zone;
SELECT * FROM analytics.vw_developer_performance ORDER BY occupied_units DESC;
GO
