# Iceberg engine spike: findings

## Setup

- Spike infrastructure (Terraform, infra/spikes/iceberg): S3 bucket, Glue database `retail_spike`, Athena workgroup `retail-spike`.
- Test data: two weeks of local silver fct_sales_daily (partitions 11451 and 11452, 21,343 rows each).

## Credentials

- Temporary credentials from `aws login` are short-lived. Expired credentials made every DuckDB request fail with "403 Forbidden," which looked like a permissions problem. A correctly signed direct request to the same endpoint, with fresh credentials, returned 200.
- Exported credentials override the profile for every tool, including Terraform. When they expire, everything fails with ExpiredToken, even though the login session is still valid. Clear and re-export them together.
- In Lambda, none of this applies: the function's role credentials are renewed automatically.
- Every "403 Forbidden" in this spike so far was caused by expired credentials. Check credentials first when a 403 appears.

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

- With the override, an incremental run replacing one partition succeeded in about 2 seconds. Athena showed 21,343 rows per partition and units matching local silver (234,793 and 236,804): no duplicates, nothing missing.
- dbt --full-refresh fails: dbt swaps tables with renames and a drop in one transaction, and Glue's Iceberg catalog cannot commit those together with data changes. Rebuilding all data works instead by running the incremental model with every partition named (delete+insert per partition). Changing a table's structure requires dropping it outside dbt (Glue API or Athena DROP TABLE), then letting dbt recreate it.

## dbt-athena (step E)

- dbt-athena 1.11.2 supports only append, microbatch, and merge for Iceberg tables. insert_overwrite (replace whole partitions) is not available.
- Whole-partition replacement works with append plus a pre-hook that deletes the requested partitions. Verified: 21,343 rows per partition after re-running week 11452, units matching local silver (234,793 and 236,804).
- The delete and the insert are separate Athena queries, not one transaction: if the insert fails, the week stays missing until the next run (a rerun fixes it).
- An incremental run is about 4 Athena queries (delete, create temp table, insert, row count) and took about 13 seconds, versus about 2 with dbt-duckdb. Each Athena query has a few seconds of start-up overhead.
- --full-refresh works: dbt-athena builds a new table and swaps it in with renames, run as separate statements.
- Cost: each run scanned under 1 MB; with Athena's 10 MB minimum per query, about 50 MB billed, roughly $0.0003 per run.

## Step G: DuckDB writing to S3 Tables (option A2)

Decision rule, set before testing:

- Choose A2 if (1) the spike model builds, replaces a partition, and full-refreshes on S3 Tables with results correct in Athena, needing only configuration (at most, the known delete macro), and (2) the real project builds and passes its tests on dbt v2 with only small changes.
- Otherwise, choose B2 (Athena writing to S3 Tables).

Findings:

- Making S3 Tables visible to Athena requires enabling the analytics integration once per region (done in the console for the spike). For the real build: automate it if Terraform or the CLI supports it; otherwise, document it as a one-time manual step.
- dbt v2 (2.0.13) bundles its own DuckDB, version 1.5.4. With it, the first incremental build crashed with the same internal error as DuckDB 1.5.6 in step B (a timestamp read as 1970). Setting iceberg_use_metadata_log = false in the profile did not prevent it.
- The AWS article's models used the `table` materialization (each table created with its data in one statement; reruns drop and recreate it) and never wrote to an existing table. Our incremental build creates the table, then writes to it, which is where the crash happens.
- The errors match two open issues in DuckDB's Iceberg extension:
  - duckdb/duckdb-iceberg#1660: a table created empty through a REST catalog cannot be read or inserted into, because its first metadata version has no metadata-log (our pattern: create, then insert).
  - duckdb/duckdb-iceberg#1475: with iceberg_use_metadata_log = true (the default), a catalog clock slightly ahead of the client's makes DuckDB read a stale snapshot and write on it. About 0.5 s of skew is enough.
  - Workaround for both: iceberg_use_metadata_log = false.
- dbt v2 can use a newer DuckDB: `dbc install duckdb` (dbc installed with `uv tool install dbc`) installed the DuckDB 2.0.1 ADBC driver, and dbt v2 used it instead of its bundled 1.5.4. Verified inside dbt v2: version() = v2.0.1, iceberg_use_metadata_log = false.
- With DuckDB 2.0.1 inside dbt v2 and the S3 Tables catalog settings: the first incremental build succeeded (2.6 s). Replacing one partition failed with the same duplicate-match error as step D, and succeeded (2.4 s) once the known delete macro was added.
- Athena read the S3 Tables table through s3tablescatalog with no Lake Formation grant needed: 21,343 rows per partition, units matching local silver (234,793 and 236,804).
- --full-refresh succeeded on S3 Tables (3.4 s), using the catalog settings stage_create_tables: false, disable_multi_table_commit: true, purge_requested: true. Athena showed correct counts and units afterward.
- Decision rule, part 1 (spike model on S3 Tables): met, with configuration plus the known delete macro.
- The real project built on dbt v2 (2.0.13) with the DuckDB 2.0.1 driver: 82 of 82 (17 models, 64 tests, 1 seed) in about 3 m 50 s, including the incremental-matches-full-rebuild and reconciliation tests. The only change: moving `meta` under `config` in the sources file, which dbt v1 also accepts.
- Decision rule, part 2 (real project on dbt v2): met.
- Result: choose A2. dbt v2 with the DuckDB 2.x driver writes Iceberg tables to S3 Tables; Athena serves them.
- Why full refresh worked on S3 Tables but not on Glue: classic dbt-duckdb swaps tables (temporary table, renames, drop) in one transaction, which Glue's catalog cannot commit. dbt v2 with stage_create_tables: false and disable_multi_table_commit: true instead drops the table and creates it again, as separate commits. Untested: whether dbt v2 with those settings (and purge_requested: false) would also work on Glue.
- Trade-off: full refresh is no longer atomic. The table is briefly missing during the rebuild, and stays missing if creation fails, until rerun.

## Cleanup

- Spike infrastructure destroyed on 2026-12-01 with `terraform destroy`, after deleting the S3 Tables table manually. The S3 Tables analytics integration remains enabled for the real build.