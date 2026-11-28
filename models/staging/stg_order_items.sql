with source as (
    select * from {{ source('jaffle_shop', 'order_items') }}
)
select
    id       as order_item_id,
    order_id,
    sku      as product_sku
from source