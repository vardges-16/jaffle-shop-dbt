with
    source as (select * from {{ source("jaffle_shop", "orders") }}),
    renamed as (
        select
            id as order_id,
            customer as customer_id,
            store_id,
            ordered_at,
            {{ cents_to_dollars("subtotal") }} as subtotal,
            {{ cents_to_dollars("tax_paid") }} as tax_paid,
            {{ cents_to_dollars("order_total") }} as order_total,
            _loaded_at
        from source
    )
select *
from renamed
