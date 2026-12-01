{#
    Before an incremental run, delete the partitions about to be rewritten,
    so append adds them back without duplicates. On the first build, the table
    doesn't exist yet, so there's nothing to delete.
#}
{% macro delete_requested_partitions() %}
    {% if is_incremental() %}
        delete from {{ this }}
        where source_partition in ('{{ var("partitions") | join("', '") }}')
    {% else %}
        select 1 -- first build: nothing to delete
    {% endif %}
{% endmacro %}