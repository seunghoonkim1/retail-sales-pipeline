{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        unique_key=['channel', 'date_day'],
        catalog_name='s3tables_rest',
        schema='retail_spike',
    )
}}

select channel, channel_item_id, date_day, pos_units, pos_sales_usd, source_partition
from local.main_silver.fct_sales_daily
where source_partition in ('{{ var("partitions") | join("', '") }}')