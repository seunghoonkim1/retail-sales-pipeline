{{
    config(
        materialized='incremental',
        table_type='iceberg',
        incremental_strategy='append',
        partitioned_by=['source_partition'],
        pre_hook="{{ delete_requested_partitions() }}",
    )
}}

select channel, channel_item_id, date_day, pos_units, pos_sales_usd, source_partition
from retail_spike.fct_sales_daily
where source_partition in ('{{ var("partitions") | join("', '") }}')