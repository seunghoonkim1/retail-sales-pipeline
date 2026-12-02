{#
    Replaces dbt's built-in delete+insert SQL for DuckDB.
    The built-in version deletes with a join, which matches each target row once per
    new row with the same key. Iceberg rejects that when the key isn't unique
    (here, whole days are replaced). This version deletes rows whose key appears
    in the distinct list of keys being replaced, so each row matches once.
#}
{% macro duckdb__get_delete_insert_merge_sql(target, source, unique_key, dest_columns, incremental_predicates) %}
    {%- set keys = unique_key if unique_key is not string else [unique_key] -%}
    {%- set columns = get_quoted_csv(dest_columns | map(attribute="name")) -%}

    delete from {{ target }}
    where ({{ keys | join(', ') }}) in (
        select distinct {{ keys | join(', ') }} from {{ source }}
    );

    insert into {{ target }} ({{ columns }})
    select {{ columns }} from {{ source }}
{% endmacro %}