"""Spike step B: can DuckDB write a partitioned Iceberg table through Glue,
delete one partition, and insert it again?

Run from the repo root, after exporting AWS credentials, AWS_ACCOUNT_ID,
and SPIKE_BUCKET. Delete any leftover table first:
  aws glue delete-table --database-name retail_spike --name fct_sales_daily
"""

import os
import time

import duckdb

ACCOUNT_ID = os.environ["AWS_ACCOUNT_ID"]
BUCKET = os.environ["SPIKE_BUCKET"]
TABLE = "glue.retail_spike.fct_sales_daily"
LOCATION = f"s3://{BUCKET}/warehouse/retail_spike/fct_sales_daily"
LOCAL_DB = "data/warehouse/dev.duckdb"


def step(con: duckdb.DuckDBPyConnection, label: str, sql: str) -> None:
    start = time.perf_counter()
    con.execute(sql)
    print(f"{label}: {time.perf_counter() - start:.2f}s")


def counts(con: duckdb.DuckDBPyConnection, label: str) -> None:
    rows = con.execute(
        f"SELECT source_partition, count(*) FROM {TABLE} GROUP BY 1 ORDER BY 1"
    ).fetchall()
    print(f"  {label}: {rows}")


con = duckdb.connect()
for extension in ("httpfs", "aws", "iceberg"):
    con.execute(f"INSTALL {extension}; LOAD {extension};")

# Credentials come from the environment variables exported in the terminal.
con.execute(
    "CREATE SECRET (TYPE s3, PROVIDER credential_chain, CHAIN 'env', REGION 'us-east-2')"
)
con.execute(f"ATTACH '{ACCOUNT_ID}' AS glue (TYPE iceberg, ENDPOINT_TYPE glue)")
con.execute(f"ATTACH '{LOCAL_DB}' AS local (READ_ONLY)")
con.execute("SET iceberg_use_metadata_log = false")

source = """
    SELECT channel, channel_item_id, date_day, pos_units, pos_sales_usd, source_partition
    FROM local.main_silver.fct_sales_daily
"""

# DuckDB can't drop Glue Iceberg tables (Glue rejects its purge request),
# so leftover tables are deleted with the AWS CLI before running this script.

step(
    con,
    "1. create empty table",
    f"CREATE TABLE {TABLE} WITH ('location' = '{LOCATION}') AS {source} LIMIT 0",
)
if os.environ.get("SKIP_PARTITION") != "1":
    step(
        con,
        "2. partition by source_partition",
        f"ALTER TABLE {TABLE} SET PARTITIONED BY (source_partition)",
    )
step(
    con,
    "3. insert two weeks",
    f"INSERT INTO {TABLE} {source} WHERE source_partition IN ('11451', '11452')",
)
counts(con, "after insert")

step(
    con, "4. delete week 11452", f"DELETE FROM {TABLE} WHERE source_partition = '11452'"
)
counts(con, "after delete")

step(
    con,
    "5. insert week 11452 again",
    f"INSERT INTO {TABLE} {source} WHERE source_partition = '11452'",
)
counts(con, "after re-insert")
