{{ config(
    materialized='incremental',
    incremental_strategy='microbatch',
    event_time='order_month',
    begin='2016-01-01',
    batch_size='month',
    lookback=1
) }}

select
    store_id,
    date_trunc('month', ordered_at)::timestamp_ntz as order_month,
    count(*)                       as orders,
    sum(order_total)               as revenue,
    sum(order_margin)              as margin
from {{ ref('fct_orders') }}   -- dbt filters this ref to each batch's month automatically
group by 1, 2