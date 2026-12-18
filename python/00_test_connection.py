"""Run this before the ingestion script to verify pytds connectivity."""
from pathlib import Path
import importlib.util

path = Path(__file__).with_name("02_extract_load.py")
spec = importlib.util.spec_from_file_location("gift_city_etl", path)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

try:
    con = module.connect_sql_server()
    try:
        cur = con.cursor()
        cur.execute("SELECT DB_NAME(), SYSTEM_USER, @@SERVERNAME")
        row = cur.fetchone()
        print("SQL Server connection: SUCCESS")
        print("Database:", row[0])
        print("Login:", row[1])
        print("Server:", row[2])
    finally:
        con.close()
except Exception as exc:
    print("SQL Server connection: FAILED")
    print(type(exc).__name__ + ": " + str(exc))
    raise SystemExit(1)
