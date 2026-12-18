/* GIFT City Phase 3 | Run AFTER 02_load_staging.sql */
USE GIFT_City_Intelligence;
GO
PRINT '1. Raw JSON integrity, count and extraction runs';
SELECT r.source_name,COUNT(*) AS raw_rows,COUNT(DISTINCT r.source_record_id) AS distinct_source_ids,
 COUNT(DISTINCT r.run_id) AS extraction_runs,
 SUM(CASE WHEN ISJSON(r.payload_json)=1 THEN 1 ELSE 0 END) AS valid_json_rows
FROM raw.api_records r GROUP BY r.source_name;
GO
PRINT '2. Staging row counts';
SELECT 'buildings' AS entity,COUNT(*) AS rows_count FROM staging.buildings
UNION ALL SELECT 'occupancy_snapshots',COUNT(*) FROM staging.occupancy_snapshots
UNION ALL SELECT 'events',COUNT(*) FROM staging.events
UNION ALL SELECT 'news',COUNT(*) FROM staging.news;
GO
PRINT '3. Missing important building fields';
SELECT building_id,building_name,building_zone,developer_name
FROM staging.buildings
WHERE NULLIF(LTRIM(RTRIM(building_name)),'') IS NULL
   OR NULLIF(LTRIM(RTRIM(building_zone)),'') IS NULL;
GO
PRINT '4. Invalid or inconsistent occupancy (review before making corrections)';
SELECT b.building_name,o.run_id,o.snapshot_at_utc,o.total_units,o.occupied_units,
 o.vacant_units,o.available_units,o.reported_occupancy_pct,o.calculated_occupancy_pct,
 CASE
 WHEN o.total_units IS NULL OR o.occupied_units IS NULL OR o.vacant_units IS NULL THEN 'MISSING_UNITS'
 WHEN o.total_units<0 OR o.occupied_units<0 OR o.vacant_units<0 THEN 'NEGATIVE_UNITS'
 WHEN o.occupied_units>o.total_units THEN 'OCCUPIED_EXCEEDS_TOTAL'
 WHEN o.occupied_units+o.vacant_units<>o.total_units THEN 'UNIT_RECONCILIATION'
 WHEN o.reported_occupancy_pct IS NOT NULL AND o.calculated_occupancy_pct IS NOT NULL
   AND ABS(o.reported_occupancy_pct-o.calculated_occupancy_pct)>1.0 THEN 'PERCENTAGE_DISCREPANCY'
 ELSE 'PASS' END AS quality_result
FROM staging.occupancy_snapshots o JOIN staging.buildings b ON b.building_id=o.building_id
ORDER BY snapshot_at_utc DESC,building_name;
GO
PRINT '5. Sample latest occupancy';
SELECT * FROM analytics.vw_latest_building_occupancy ORDER BY building_name;
GO
PRINT '6. Idempotency: rerun 02_load_staging.sql and check snapshots count is unchanged';
SELECT COUNT(*) AS snapshot_rows,COUNT(DISTINCT run_id) AS distinct_snapshot_runs
FROM staging.occupancy_snapshots;
GO
