{{ config(
    materialized='incremental',
    unique_key='order_item_id',
    incremental_strategy='merge',
    on_schema_change='append_new_columns'
) }}

select * from {{ ref('int_order_items_enriched') }}

{% if is_incremental() %}
  -- 3-day lookback catches late-arriving rows; merge on unique_key prevents duplicates
  where ordered_at >= (select dateadd('day', -3, max(ordered_at)) from {{ this }})
{% endif %}