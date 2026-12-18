
"""
GIFT City Urban Development & Occupancy Intelligence
Phase 2: API Extraction and SQL Server Raw Data Ingestion

Sources:
1. Building Occupancy
2. Events
3. News

Database: Microsoft SQL Server
Driver: python-tds
"""

import os
import json
import uuid
import hashlib
import logging
from datetime import datetime, timezone

import requests
import pytds

from dotenv import load_dotenv
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry


# ============================================================
# 1. CONFIGURATION
# ============================================================

load_dotenv()

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s"
)

logger = logging.getLogger("GIFT_CITY_ETL")

BASE_URL = "https://api.giftgujarat.in"

SOURCES = {
    "BUILDINGS": (
        f"{BASE_URL}/api/addBuilding/"
        "occupancy-allbuilding-new"
    ),
    "EVENTS": (
        f"{BASE_URL}/api/updates?updateTypes=EVENTS"
    ),
    "NEWS": (
        f"{BASE_URL}/api/updates?updateTypes=NEWS"
    )
}


# ============================================================
# 2. SQL SERVER CONNECTION
# ============================================================

def connect_sql_server():

    server = os.getenv("SQL_SERVER", "127.0.0.1")
    port = int(os.getenv("SQL_PORT", "1433"))
    database = os.getenv(
        "SQL_DATABASE",
        "GIFT_City_Intelligence"
    )

    auth = os.getenv("SQL_AUTH", "windows").lower()

    connection_settings = {
        "dsn": server,
        "port": port,
        "database": database,
        "autocommit": False,
        "login_timeout": 15,
        "appname": "GIFT_City_Intelligence_ETL"
    }

    if auth == "windows":
        connection_settings["use_sso"] = True

    elif auth == "sql":

        username = os.getenv("SQL_USER")
        password = os.getenv("SQL_PASSWORD")

        if not username or not password:
            raise ValueError(
                "SQL_USER and SQL_PASSWORD are required."
            )

        connection_settings["user"] = username
        connection_settings["password"] = password

    else:
        raise ValueError("SQL_AUTH must be windows or sql")

    connection = pytds.connect(**connection_settings)

    logger.info("SQL Server connection established.")

    return connection


# ============================================================
# 3. HTTP SESSION WITH RETRIES
# ============================================================

def create_http_session():

    session = requests.Session()

    retry_strategy = Retry(
        total=3,
        connect=3,
        read=3,
        backoff_factor=1,
        status_forcelist=[429, 500, 502, 503, 504],
        allowed_methods=["GET"]
    )

    adapter = HTTPAdapter(max_retries=retry_strategy)

    session.mount("https://", adapter)

    session.headers.update({
        "Accept": "application/json",
        "User-Agent": "gift-city-analytics-portfolio/1.0"
    })

    return session


# ============================================================
# 4. EXTRACT API DATA
# ============================================================

def extract_api_data(session, endpoint):

    response = session.get(
        endpoint,
        timeout=(10, 45)
    )

    response.raise_for_status()

    payload = response.json()

    if not isinstance(payload, dict):
        raise ValueError("Unexpected API response format.")

    if payload.get("status") is not True:
        raise ValueError(
            "API returned an unsuccessful status."
        )

    records = payload.get("data")

    if not isinstance(records, list):
        raise ValueError(
            "API response does not contain a data array."
        )

    if not all(isinstance(item, dict) for item in records):
        raise ValueError(
            "API data contains invalid records."
        )

    reported_total = payload.get("total")

    if reported_total is not None:

        if (
            not isinstance(reported_total, int)
            or isinstance(reported_total, bool)
        ):
            raise ValueError(
                "API reported total is not an integer."
            )

        if reported_total != len(records):
            logger.warning(
                "API total is %s but returned %s records. "
                "Check whether pagination is required.",
                reported_total,
                len(records)
            )

    return response.status_code, records, reported_total


# ============================================================
# 5. GENERATE HASH
# ============================================================

def generate_record_hash(record):

    json_string = json.dumps(
        record,
        sort_keys=True,
        ensure_ascii=False,
        separators=(",", ":")
    )

    record_hash = hashlib.sha256(
        json_string.encode("utf-8")
    ).hexdigest()

    return json_string, record_hash


# ============================================================
# 6. SAVE API DATA INTO SQL SERVER
# ============================================================

def save_api_run(connection, session, source, endpoint):

    run_id = str(uuid.uuid4())

    started_at = datetime.now(
        timezone.utc
    ).replace(tzinfo=None)

    cursor = connection.cursor()

    http_status = None

    # Record ETL execution start
    cursor.execute(
        """
        INSERT INTO raw.api_run_log
        (
            run_id,
            source_name,
            endpoint_url,
            started_at_utc,
            run_status
        )
        VALUES (%s, %s, %s, %s, 'RUNNING')
        """,
        (
            str(run_id),
            source,
            endpoint,
            started_at
        )
    )

    connection.commit()

    try:

        logger.info("Extracting %s API...", source)

        http_status, records, reported_total = (
            extract_api_data(session, endpoint)
        )

        logger.info(
            "%s: %s records received.",
            source,
            len(records)
        )

        prepared_records = []

        seen_ids = set()

        # Validate records before database insertion
        for index, record in enumerate(records):

            source_record_id = record.get("_id")

            if (
                not isinstance(source_record_id, str)
                or not source_record_id.strip()
            ):
                raise ValueError(
                    f"Invalid _id at record {index}"
                )

            if source_record_id in seen_ids:
                raise ValueError(
                    f"Duplicate _id: {source_record_id}"
                )

            seen_ids.add(source_record_id)

            json_payload, payload_hash = (
                generate_record_hash(record)
            )

            source_updated_at = record.get("updatedAt")

            if source_updated_at is not None:
                source_updated_at = str(source_updated_at)

            prepared_records.append(
                (
                    run_id,
                    source,
                    source_record_id,
                    source_updated_at,
                    json_payload,
                    payload_hash
                )
            )

        # Insert individual JSON records
        for row in prepared_records:

            cursor.execute(
                """
                INSERT INTO raw.api_records
                (
                    run_id,
                    source_name,
                    source_record_id,
                    source_updated_at,
                    payload_json,
                    payload_sha256
                )
                VALUES (%s, %s, %s, %s, %s, %s)
                """,
                row
            )

        # Mark execution successful
        cursor.execute(
            """
            UPDATE raw.api_run_log

            SET
                finished_at_utc = SYSUTCDATETIME(),
                run_status = 'SUCCESS',
                http_status = %s,
                records_received = %s,
                records_inserted = %s,
                api_reported_total = %s

            WHERE run_id = %s
            """,
            (
                http_status,
                len(records),
                len(prepared_records),
                reported_total,
                run_id
            )
        )

        connection.commit()

        logger.info(
            "SUCCESS: %s | Records inserted: %s",
            source,
            len(prepared_records)
        )

        return True

    except Exception as error:

        connection.rollback()

        try:

            cursor.execute(
                """
                UPDATE raw.api_run_log

                SET
                    finished_at_utc = SYSUTCDATETIME(),
                    run_status = 'FAILED',
                    http_status = %s,
                    error_message = %s

                WHERE run_id = %s
                """,
                (
                    http_status,
                    str(error)[:2000],
                    run_id
                )
            )

            connection.commit()

        except Exception:
            connection.rollback()
            logger.exception(
                "Failed to update the ETL run log."
            )

        logger.exception(
            "FAILED: %s | Error: %s",
            source,
            error
        )

        return False


# ============================================================
# 7. MAIN ETL PIPELINE
# ============================================================

def main():

    logger.info("=" * 55)
    logger.info("GIFT CITY DATA INGESTION STARTED")
    logger.info("=" * 55)

    connection = connect_sql_server()

    results = {}

    try:

        with create_http_session() as session:

            for source, endpoint in SOURCES.items():

                success = save_api_run(
                    connection,
                    session,
                    source,
                    endpoint
                )

                results[source] = success

    finally:
        connection.close()

    logger.info("=" * 55)
    logger.info("ETL EXECUTION SUMMARY")
    logger.info("=" * 55)

    for source, success in results.items():

        status = "SUCCESS" if success else "FAILED"

        logger.info("%s: %s", source, status)

    if not all(results.values()):
        raise SystemExit(
            "One or more API loads failed. "
            "Check raw.api_run_log in SQL Server."
        )

    logger.info("ALL THREE API LOADS COMPLETED.")


# ============================================================
# 8. EXECUTION
# ============================================================

if __name__ == "__main__":
    main()
