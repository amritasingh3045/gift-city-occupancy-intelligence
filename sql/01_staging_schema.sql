/* GIFT City Phase 3 | SQL Server | Execute after Phase 2 | Repeatable DDL */
USE GIFT_City_Intelligence;
GO
IF SCHEMA_ID(N'staging') IS NULL EXEC(N'CREATE SCHEMA staging');
GO
IF SCHEMA_ID(N'analytics') IS NULL EXEC(N'CREATE SCHEMA analytics');
GO
IF OBJECT_ID(N'staging.buildings', N'U') IS NULL
BEGIN
 CREATE TABLE staging.buildings (
  building_id NVARCHAR(200) NOT NULL CONSTRAINT PK_stg_buildings PRIMARY KEY,
  building_name NVARCHAR(500) NULL,
  developer_id NVARCHAR(200) NULL,
  developer_name NVARCHAR(500) NULL,
  building_zone NVARCHAR(50) NULL,
  building_type NVARCHAR(100) NULL,
  development_status NVARCHAR(100) NULL,
  building_address NVARCHAR(1000) NULL,
  building_footprint NVARCHAR(100) NULL,
  development_rights_value DECIMAL(20,2) NULL,
  is_active BIT NULL,
  source_updated_at DATETIME2(3) NULL,
  last_seen_run_id UNIQUEIDENTIFIER NOT NULL,
  last_loaded_at_utc DATETIME2(3) NOT NULL CONSTRAINT DF_stg_buildings_loaded DEFAULT SYSUTCDATETIME(),
  CONSTRAINT FK_stg_buildings_run FOREIGN KEY (last_seen_run_id) REFERENCES raw.api_run_log(run_id)
 );
END;
GO
IF OBJECT_ID(N'staging.occupancy_snapshots', N'U') IS NULL
BEGIN
 CREATE TABLE staging.occupancy_snapshots (
  run_id UNIQUEIDENTIFIER NOT NULL,
  building_id NVARCHAR(200) NOT NULL,
  snapshot_at_utc DATETIME2(3) NOT NULL,
  total_units INT NULL,
  occupied_units INT NULL,
  vacant_units INT NULL,
  available_units INT NULL,
  reported_occupancy_pct DECIMAL(9,3) NULL,
  calculated_occupancy_pct AS (CONVERT(DECIMAL(9,3),
      100.0 * occupied_units / NULLIF(total_units,0))) PERSISTED,
  payload_sha256 CHAR(64) NOT NULL,
  CONSTRAINT PK_stg_occupancy PRIMARY KEY (run_id,building_id),
  CONSTRAINT FK_stg_occ_run FOREIGN KEY (run_id) REFERENCES raw.api_run_log(run_id),
  CONSTRAINT FK_stg_occ_building FOREIGN KEY (building_id) REFERENCES staging.buildings(building_id)
 );
 CREATE INDEX IX_stg_occ_building_time ON staging.occupancy_snapshots(building_id,snapshot_at_utc DESC)
  INCLUDE (total_units,occupied_units,vacant_units,available_units);
END;
GO
IF OBJECT_ID(N'staging.events', N'U') IS NULL
BEGIN
 CREATE TABLE staging.events (
  event_id NVARCHAR(200) NOT NULL CONSTRAINT PK_stg_events PRIMARY KEY,
  title NVARCHAR(1000) NULL,
  event_date DATE NULL,
  created_at DATETIME2(3) NULL,
  updated_at DATETIME2(3) NULL,
  description_one NVARCHAR(MAX) NULL,
  description_two NVARCHAR(MAX) NULL,
  description_three NVARCHAR(MAX) NULL,
  media_json NVARCHAR(MAX) NULL,
  is_active BIT NULL,
  last_seen_run_id UNIQUEIDENTIFIER NOT NULL,
  last_loaded_at_utc DATETIME2(3) NOT NULL CONSTRAINT DF_stg_events_loaded DEFAULT SYSUTCDATETIME(),
  CONSTRAINT FK_stg_events_run FOREIGN KEY (last_seen_run_id) REFERENCES raw.api_run_log(run_id)
 );
 CREATE INDEX IX_stg_events_date ON staging.events(event_date);
END;
GO
IF OBJECT_ID(N'staging.news', N'U') IS NULL
BEGIN
 CREATE TABLE staging.news (
  news_id NVARCHAR(200) NOT NULL CONSTRAINT PK_stg_news PRIMARY KEY,
  title NVARCHAR(1000) NULL,
  news_date DATE NULL,
  created_at DATETIME2(3) NULL,
  updated_at DATETIME2(3) NULL,
  description_one NVARCHAR(MAX) NULL,
  description_two NVARCHAR(MAX) NULL,
  description_three NVARCHAR(MAX) NULL,
  media_json NVARCHAR(MAX) NULL,
  is_active BIT NULL,
  last_seen_run_id UNIQUEIDENTIFIER NOT NULL,
  last_loaded_at_utc DATETIME2(3) NOT NULL CONSTRAINT DF_stg_news_loaded DEFAULT SYSUTCDATETIME(),
  CONSTRAINT FK_stg_news_run FOREIGN KEY (last_seen_run_id) REFERENCES raw.api_run_log(run_id)
 );
 CREATE INDEX IX_stg_news_date ON staging.news(news_date);
END;
GO
SELECT s.name AS schema_name,t.name AS table_name
FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id
WHERE s.name='staging' ORDER BY t.name;
GO
