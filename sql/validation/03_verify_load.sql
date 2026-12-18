USE GIFT_City_Intelligence;
GO
SELECT TOP (20) source_name, run_status, started_at_utc, finished_at_utc,
    http_status, records_received, records_inserted, api_reported_total, error_message
FROM raw.api_run_log ORDER BY started_at_utc DESC;
GO
SELECT source_name, COUNT(*) AS raw_record_rows,
    COUNT(DISTINCT source_record_id) AS unique_source_records,
    COUNT(DISTINCT run_id) AS successful_or_partial_run_ids
FROM raw.api_records GROUP BY source_name;
GO
-- SQL Server JSON query proof: building occupancy fields from most recent successful run
WITH latest AS (
    SELECT source_name, MAX(started_at_utc) AS latest_start
    FROM raw.api_run_log WHERE run_status='SUCCESS' GROUP BY source_name
)
SELECT TOP (25)
  r.source_record_id,
  JSON_VALUE(r.payload_json, '$.buildingname') AS building_name,
  JSON_VALUE(r.payload_json, '$.buildingzone') AS building_zone,
  TRY_CONVERT(INT, JSON_VALUE(r.payload_json, '$.totalUnits')) AS total_units,
  TRY_CONVERT(INT, JSON_VALUE(r.payload_json, '$.occupiedUnits')) AS occupied_units,
  TRY_CONVERT(INT, JSON_VALUE(r.payload_json, '$.vacantUnits')) AS vacant_units
FROM raw.api_records r
JOIN raw.api_run_log l ON l.run_id=r.run_id
JOIN latest t ON t.source_name=l.source_name AND t.latest_start=l.started_at_utc
WHERE r.source_name='BUILDINGS' AND l.run_status='SUCCESS'
ORDER BY building_name;
GO
