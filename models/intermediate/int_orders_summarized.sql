select
    order_id,
    count(*)                                          as item_count,
    sum(case when is_food_item  then 1 else 0 end)    as food_item_count,
    sum(case when is_drink_item then 1 else 0 end)    as drink_item_count,
    sum(supply_cost)                                  as order_supply_cost,
    sum(gross_margin)                                 as order_gross_margin
from {{ ref('int_order_items_enriched') }}
group by order_id