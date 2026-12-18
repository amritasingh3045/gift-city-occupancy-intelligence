/* GIFT City Intelligence — Phase 2: raw ingestion layer
   Run against GIFT_City_Intelligence in SSMS. Safe to rerun. */
USE GIFT_City_Intelligence;
GO
IF SCHEMA_ID(N'raw') IS NULL EXEC(N'CREATE SCHEMA raw');
GO
IF OBJECT_ID(N'raw.api_run_log', N'U') IS NULL
BEGIN
    CREATE TABLE raw.api_run_log (
        run_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_api_run_log PRIMARY KEY,
        source_name NVARCHAR(40) NOT NULL,
        endpoint_url NVARCHAR(1000) NOT NULL,
        started_at_utc DATETIME2(3) NOT NULL CONSTRAINT DF_api_run_started DEFAULT SYSUTCDATETIME(),
        finished_at_utc DATETIME2(3) NULL,
        run_status VARCHAR(12) NOT NULL CONSTRAINT DF_api_run_status DEFAULT 'RUNNING',
        http_status INT NULL,
        records_received INT NULL,
        records_inserted INT NULL,
        api_reported_total INT NULL,
        error_message NVARCHAR(2000) NULL,
        CONSTRAINT CK_api_run_source CHECK (source_name IN (N'BUILDINGS',N'EVENTS',N'NEWS')),
        CONSTRAINT CK_api_run_status CHECK (run_status IN ('RUNNING','SUCCESS','FAILED')),
        CONSTRAINT CK_api_run_counts CHECK (
            (records_received IS NULL OR records_received >= 0) AND
            (records_inserted IS NULL OR records_inserted >= 0) AND
            (api_reported_total IS NULL OR api_reported_total >= 0)
        )
    );
END;
GO
IF OBJECT_ID(N'raw.api_records', N'U') IS NULL
BEGIN
    CREATE TABLE raw.api_records (
        raw_record_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_api_records PRIMARY KEY,
        run_id UNIQUEIDENTIFIER NOT NULL,
        source_name NVARCHAR(40) NOT NULL,
        source_record_id NVARCHAR(200) NOT NULL,
        extracted_at_utc DATETIME2(3) NOT NULL CONSTRAINT DF_api_records_extracted DEFAULT SYSUTCDATETIME(),
        source_updated_at NVARCHAR(60) NULL,
        payload_json NVARCHAR(MAX) NOT NULL,
        payload_sha256 CHAR(64) NOT NULL,
        CONSTRAINT FK_api_records_run FOREIGN KEY (run_id) REFERENCES raw.api_run_log(run_id),
        CONSTRAINT UQ_api_records_run_source_id UNIQUE (run_id, source_name, source_record_id),
        CONSTRAINT CK_api_records_source CHECK (source_name IN (N'BUILDINGS',N'EVENTS',N'NEWS')),
        CONSTRAINT CK_api_records_valid_json CHECK (ISJSON(payload_json) = 1)
    );
    CREATE INDEX IX_api_records_source_id_time
        ON raw.api_records(source_name, source_record_id, extracted_at_utc DESC);
END;
GO
-- Validate empty tables or inspect after your first ETL run.
SELECT name, schema_name(schema_id) AS schema_name
FROM sys.tables WHERE schema_id = SCHEMA_ID(N'raw')
ORDER BY name;
GO
