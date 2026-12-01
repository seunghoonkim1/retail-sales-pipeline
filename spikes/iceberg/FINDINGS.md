# Iceberg engine spike: findings

## Setup

- Spike infrastructure (Terraform, infra/spikes/iceberg): S3 bucket, Glue database `retail_spike`, Athena workgroup `retail-spike`.
- Test data: two weeks of local silver fct_sales_daily (partitions 11451 and 11452, 21,343 rows each).

## Credentials

- Temporary credentials from `aws login` are short-lived. Expired credentials made every DuckDB request fail with "403 Forbidden," which looked like a permissions problem. A correctly signed direct request to the same endpoint, with fresh credentials, returned 200.
- Exported credentials override the profile for every tool, including Terraform. When they expire, everything fails with ExpiredToken, even though the login session is still valid. Clear and re-export them together.
- In Lambda, none of this applies: the function's role credentials are renewed automatically.

## DuckDB + Glue

- Glue's Iceberg REST endpoint works with this account's role: no Lake Formation setup or extra permissions were needed.
- DuckDB's documentation marks Glue support as experimental.
- Glue does not assign table locations: each table needs an explicit `WITH ('location' = ...)`. The Glue database's default location is not applied.
- DuckDB cannot drop Glue Iceberg tables: Glue rejects its purge request. Tables must be deleted through the Glue API instead. This affects any workflow that drops and recreates tables, such as a dbt full refresh.
- DuckDB 1.5.6: every operation on a Glue Iceberg table after creating it crashed with an internal error (a timestamp read as 1970). Not usable.
- Latest DuckDB: no crash, but operations right after creating a table failed because the table's history seemed to start after the transaction began. WSL and AWS clocks differed by about one second. Workaround: `SET iceberg_use_metadata_log = false`.
- DuckDB 2.0.1, with that setting: create, partition, insert, delete a partition, and re-insert all worked. Each step took under 1 second for 2 weeks of data (42,686 rows); counts were exact after each step.
- The project uses DuckDB 1.5.6, so writing Iceberg with DuckDB means upgrading to 2.x, and dbt-duckdb must support it (step D).

## Athena reads DuckDB's tables (step C)

- Athena read the table DuckDB wrote, applying DuckDB's delete file correctly: 21,343 rows per partition, not the 42,686 it would show if deleted rows were included.
- Total units and sales per partition matched local silver exactly (11451: 234,793 units, $714,776.28; 11452: 236,804 units, $705,245.44).
- The count query took under 1 second and scanned 20 bytes: Athena answered from Iceberg's metadata rather than reading the data files.

## dbt-duckdb (step D)

- (to be filled in)

## dbt-athena (step E)

- (to be filled in)