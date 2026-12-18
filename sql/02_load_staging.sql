/* GIFT City Phase 3 | Re-runnable staging load. Requires latest SUCCESS runs.
   Do not delete raw history. No MERGE to avoid unnecessary complexity.
*/
USE GIFT_City_Intelligence;
GO
SET XACT_ABORT ON;
BEGIN TRY
 BEGIN TRAN;
 DECLARE @latest_buildings UNIQUEIDENTIFIER, @latest_events UNIQUEIDENTIFIER, @latest_news UNIQUEIDENTIFIER;
 SELECT TOP (1) @latest_buildings=run_id FROM raw.api_run_log
  WHERE source_name=N'BUILDINGS' AND run_status='SUCCESS' ORDER BY started_at_utc DESC,run_id DESC;
 SELECT TOP (1) @latest_events=run_id FROM raw.api_run_log
  WHERE source_name=N'EVENTS' AND run_status='SUCCESS' ORDER BY started_at_utc DESC,run_id DESC;
 SELECT TOP (1) @latest_news=run_id FROM raw.api_run_log
  WHERE source_name=N'NEWS' AND run_status='SUCCESS' ORDER BY started_at_utc DESC,run_id DESC;
 IF @latest_buildings IS NULL OR @latest_events IS NULL OR @latest_news IS NULL
    THROW 51000,'Need at least one SUCCESS run for each of BUILDINGS, EVENTS and NEWS.',1;

 /* Build master and snapshots from ALL successful building runs.
    Master: latest raw observation per building; snapshot: one row per run+building.
    If older data are reprocessed after new, master still uses newest run. */
 ;WITH normalized AS (
   SELECT r.run_id, r.source_record_id AS building_id, l.started_at_utc AS snapshot_at_utc,
      JSON_VALUE(r.payload_json,'$.buildingname') AS building_name,
      JSON_VALUE(r.payload_json,'$.developerid') AS developer_id,
      JSON_VALUE(r.payload_json,'$.developerName') AS developer_name,
      JSON_VALUE(r.payload_json,'$.buildingzone') AS building_zone,
      JSON_VALUE(r.payload_json,'$.buildingType') AS building_type,
      JSON_VALUE(r.payload_json,'$.developmentStatus') AS development_status,
      JSON_VALUE(r.payload_json,'$.buildingaddress') AS building_address,
      JSON_VALUE(r.payload_json,'$.buildingfootprint') AS building_footprint,
      TRY_CONVERT(DECIMAL(20,2),REPLACE(JSON_VALUE(r.payload_json,'$.developmentrights'),',','')) AS development_rights_value,
      TRY_CONVERT(BIT,JSON_VALUE(r.payload_json,'$.isActive')) AS is_active,
      TRY_CONVERT(DATETIME2(3),TRY_CONVERT(DATETIMEOFFSET(3),JSON_VALUE(r.payload_json,'$.updatedAt'),127)) AS source_updated_at,
      ROW_NUMBER() OVER(PARTITION BY r.source_record_id ORDER BY l.started_at_utc DESC,r.raw_record_id DESC) AS rn
   FROM raw.api_records r JOIN raw.api_run_log l ON l.run_id=r.run_id
   WHERE r.source_name=N'BUILDINGS' AND l.run_status='SUCCESS'
 )
 SELECT * INTO #latest_building FROM normalized WHERE rn=1;
 UPDATE b SET
  b.building_name=n.building_name,b.developer_id=n.developer_id,b.developer_name=n.developer_name,
  b.building_zone=n.building_zone,b.building_type=n.building_type,b.development_status=n.development_status,
  b.building_address=n.building_address,b.building_footprint=n.building_footprint,
  b.development_rights_value=n.development_rights_value,b.is_active=n.is_active,
  b.source_updated_at=n.source_updated_at,b.last_seen_run_id=n.run_id,b.last_loaded_at_utc=SYSUTCDATETIME()
 FROM staging.buildings b JOIN #latest_building n ON n.building_id=b.building_id;
 INSERT INTO staging.buildings(building_id,building_name,developer_id,developer_name,building_zone,building_type,
  development_status,building_address,building_footprint,development_rights_value,is_active,source_updated_at,last_seen_run_id)
 SELECT n.building_id,n.building_name,n.developer_id,n.developer_name,n.building_zone,n.building_type,
  n.development_status,n.building_address,n.building_footprint,n.development_rights_value,n.is_active,n.source_updated_at,n.run_id
 FROM #latest_building n WHERE NOT EXISTS (SELECT 1 FROM staging.buildings b WHERE b.building_id=n.building_id);

 INSERT INTO staging.occupancy_snapshots(run_id,building_id,snapshot_at_utc,total_units,occupied_units,
  vacant_units,available_units,reported_occupancy_pct,payload_sha256)
 SELECT r.run_id,r.source_record_id,l.started_at_utc,
  TRY_CONVERT(INT,JSON_VALUE(r.payload_json,'$.totalUnits')),
  TRY_CONVERT(INT,JSON_VALUE(r.payload_json,'$.occupiedUnits')),
  TRY_CONVERT(INT,JSON_VALUE(r.payload_json,'$.vacantUnits')),
  TRY_CONVERT(INT,JSON_VALUE(r.payload_json,'$.availableUnits')),
  TRY_CONVERT(DECIMAL(9,3),JSON_VALUE(r.payload_json,'$.occupancyPercent')),r.payload_sha256
 FROM raw.api_records r JOIN raw.api_run_log l ON l.run_id=r.run_id
 WHERE r.source_name=N'BUILDINGS' AND l.run_status='SUCCESS'
 AND NOT EXISTS (SELECT 1 FROM staging.occupancy_snapshots o WHERE o.run_id=r.run_id AND o.building_id=r.source_record_id);

 /* Upsert latest versions of events/news: no invented links to buildings. */
 ;WITH ranked AS (
  SELECT r.source_record_id AS event_id,r.run_id,r.payload_json,
  ROW_NUMBER() OVER(PARTITION BY r.source_record_id ORDER BY l.started_at_utc DESC,r.raw_record_id DESC) AS rn
  FROM raw.api_records r JOIN raw.api_run_log l ON r.run_id=l.run_id
  WHERE r.source_name=N'EVENTS' AND l.run_status='SUCCESS'
 )
 SELECT event_id,run_id,
  JSON_VALUE(payload_json,'$.title') AS title,
  TRY_CONVERT(DATE,JSON_VALUE(payload_json,'$.date'),23) AS event_date,
  TRY_CONVERT(DATETIME2(3),TRY_CONVERT(DATETIMEOFFSET(3),JSON_VALUE(payload_json,'$.createdAt'),127)) AS created_at,
  TRY_CONVERT(DATETIME2(3),TRY_CONVERT(DATETIMEOFFSET(3),JSON_VALUE(payload_json,'$.updatedAt'),127)) AS updated_at,
  JSON_VALUE(payload_json,'$.descriptionOne') AS description_one,
  JSON_VALUE(payload_json,'$.descriptionTwo') AS description_two,
  JSON_VALUE(payload_json,'$.descriptionThree') AS description_three,
  JSON_QUERY(payload_json,'$.images') AS media_json,
  TRY_CONVERT(BIT,JSON_VALUE(payload_json,'$.isActive')) AS is_active
 INTO #latest_events FROM ranked WHERE rn=1;
 UPDATE e SET e.title=n.title,e.event_date=n.event_date,e.created_at=n.created_at,e.updated_at=n.updated_at,
  e.description_one=n.description_one,e.description_two=n.description_two,e.description_three=n.description_three,
  e.media_json=n.media_json,e.is_active=n.is_active,e.last_seen_run_id=n.run_id,e.last_loaded_at_utc=SYSUTCDATETIME()
 FROM staging.events e JOIN #latest_events n ON e.event_id=n.event_id;
 INSERT INTO staging.events(event_id,title,event_date,created_at,updated_at,description_one,description_two,description_three,media_json,is_active,last_seen_run_id)
 SELECT n.event_id,n.title,n.event_date,n.created_at,n.updated_at,n.description_one,n.description_two,n.description_three,n.media_json,n.is_active,n.run_id
 FROM #latest_events n WHERE NOT EXISTS(SELECT 1 FROM staging.events e WHERE e.event_id=n.event_id);

 ;WITH ranked AS (
  SELECT r.source_record_id AS news_id,r.run_id,r.payload_json,
  ROW_NUMBER() OVER(PARTITION BY r.source_record_id ORDER BY l.started_at_utc DESC,r.raw_record_id DESC) AS rn
  FROM raw.api_records r JOIN raw.api_run_log l ON r.run_id=l.run_id
  WHERE r.source_name=N'NEWS' AND l.run_status='SUCCESS'
 )
 SELECT news_id,run_id,
  JSON_VALUE(payload_json,'$.title') AS title,
  TRY_CONVERT(DATE,JSON_VALUE(payload_json,'$.date'),23) AS news_date,
  TRY_CONVERT(DATETIME2(3),TRY_CONVERT(DATETIMEOFFSET(3),JSON_VALUE(payload_json,'$.createdAt'),127)) AS created_at,
  TRY_CONVERT(DATETIME2(3),TRY_CONVERT(DATETIMEOFFSET(3),JSON_VALUE(payload_json,'$.updatedAt'),127)) AS updated_at,
  JSON_VALUE(payload_json,'$.descriptionOne') AS description_one,
  JSON_VALUE(payload_json,'$.descriptionTwo') AS description_two,
  JSON_VALUE(payload_json,'$.descriptionThree') AS description_three,
  JSON_QUERY(payload_json,'$.images') AS media_json,
  TRY_CONVERT(BIT,JSON_VALUE(payload_json,'$.isActive')) AS is_active
 INTO #latest_news FROM ranked WHERE rn=1;
 UPDATE e SET e.title=n.title,e.news_date=n.news_date,e.created_at=n.created_at,e.updated_at=n.updated_at,
  e.description_one=n.description_one,e.description_two=n.description_two,e.description_three=n.description_three,
  e.media_json=n.media_json,e.is_active=n.is_active,e.last_seen_run_id=n.run_id,e.last_loaded_at_utc=SYSUTCDATETIME()
 FROM staging.news e JOIN #latest_news n ON e.news_id=n.news_id;
 INSERT INTO staging.news(news_id,title,news_date,created_at,updated_at,description_one,description_two,description_three,media_json,is_active,last_seen_run_id)
 SELECT n.news_id,n.title,n.news_date,n.created_at,n.updated_at,n.description_one,n.description_two,n.description_three,n.media_json,n.is_active,n.run_id
 FROM #latest_news n WHERE NOT EXISTS(SELECT 1 FROM staging.news e WHERE e.news_id=n.news_id);
 COMMIT;
 PRINT 'Staging load completed successfully.';
END TRY
BEGIN CATCH
 IF @@TRANCOUNT>0 ROLLBACK;
 THROW;
END CATCH;
GO
SELECT 'buildings' AS table_name, COUNT(*) AS row_count FROM staging.buildings
UNION ALL SELECT 'occupancy_snapshots',COUNT(*) FROM staging.occupancy_snapshots
UNION ALL SELECT 'events',COUNT(*) FROM staging.events
UNION ALL SELECT 'news',COUNT(*) FROM staging.news;
GO
