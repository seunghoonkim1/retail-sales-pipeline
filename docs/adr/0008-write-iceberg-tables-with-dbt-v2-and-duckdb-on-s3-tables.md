# 8. Write Iceberg tables with dbt v2 and DuckDB on S3 Tables

Date: 2026-12-01

## Status

Accepted.

## Context

In the cloud, silver and gold will be Apache Iceberg tables in S3, so that Athena (and through it, Power BI) can read them. Two choices had to be made:

- **Storage:** plain S3 with the Glue catalog (we run table maintenance), or S3 Tables (AWS-managed Iceberg storage with automatic compaction and snapshot cleanup).
- **Write engine:** DuckDB through dbt (models unchanged, same engine locally and in the cloud), or Athena through dbt-athena (mature and managed, but a different SQL dialect, so the models would need rewriting).

A spike tested each combination with the pipeline's real pattern: build, replace one partition (delete+insert on channel + date_day), and full refresh, checking results through Athena. Evidence: [spikes/iceberg/FINDINGS.md](../../spikes/iceberg/FINDINGS.md).

| Option | Result |
|---|---|
| A1: DuckDB (dbt-duckdb) + Glue | Worked with DuckDB 2.x, a custom delete macro, and a metadata setting; full refresh failed |
| B1: Athena (dbt-athena) + Glue | Worked with a pre-hook delete plus append (not one transaction); models would need rewriting |
| A2: DuckDB (dbt v2) + S3 Tables | Worked with the DuckDB 2.0.1 driver, catalog settings, the delete macro, and the metadata setting, including full refresh |
| B2: Athena + S3 Tables | Not tested; the fallback |

A decision rule was recorded before testing A2: choose A2 only if (1) the spike model builds, replaces a partition, and fully refreshes on S3 Tables with correct results in Athena, using configuration plus at most the known delete macro, and (2) the real project builds and passes its tests on dbt v2 with only small changes. Otherwise, choose B2. Both conditions were met: the real project built 82 of 82 on dbt v2 with one small change.

## Decision

- Silver and gold are Iceberg tables in **S3 Tables**, read by Athena through the Glue integration (s3tablescatalog).
- They are written by **dbt v2 running DuckDB**, using the **DuckDB 2.x ADBC driver** installed with dbc, not dbt v2's bundled DuckDB.
- Required configuration: the S3 Tables catalog settings (stage_create_tables: false, disable_multi_table_commit: true, purge_requested: true), `iceberg_use_metadata_log = false`, and a delete macro that deletes by the distinct list of keys being replaced.
- Exact versions of dbt and the DuckDB driver are pinned.

## Consequences

Positive:
- The models, tests, and local DuckDB workflow carry over unchanged; local and cloud run the same engine.
- AWS handles table maintenance (compaction, snapshot cleanup).
- Full refresh works.
- Cost at this scale is well under $1 a month.

Negative, with mitigations:
- Every part is new: dbt v2's catalog support is experimental, and DuckDB 2.0 is a new major version. Mitigation: pinned versions, and an end-to-end test against S3 Tables before any version change.
- Two open DuckDB Iceberg issues (duckdb/duckdb-iceberg#1660, #1475) require `iceberg_use_metadata_log = false`. Mitigation: track both; remove the workaround once fixed.
- The DuckDB driver is installed separately from dbt. Mitigation: install it the same way locally, in CI, and in the cloud runtime.
- Making S3 Tables visible to Athena needs a one-time integration per region. Mitigation: automate it if supported, otherwise document it as a manual step.
- Full refresh drops and recreates each table, so it is not atomic: the table is briefly missing, and stays missing if creation fails. Mitigation: full refreshes are rare (normal runs replace partitions), run them when nobody is querying, and rerun on failure (everything rebuilds from bronze).

Fallback: if A2 proves unreliable, B2 (Athena writing to S3 Tables) keeps the same storage; switching costs the model rewrite to Athena's SQL dialect, but moves no data.

## Follow-ups

1. Upgrade the project to dbt v2 with the DuckDB 2.x driver (including moving `meta` under `config` in the sources file).
2. Define S3 Tables, the namespaces, and IAM permissions in Terraform for dev and prod.
3. Add the end-to-end test against S3 Tables.