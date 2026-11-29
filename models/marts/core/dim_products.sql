with products as (
    select * from {{ ref('stg_products') }}
),
labels as (
    select * from {{ ref('product_type_labels') }}
),
costs as (
    select product_sku, sum(supply_cost) as unit_supply_cost, count(*) as supply_count
    from {{ ref('stg_supplies') }}
    group by product_sku
)
select
    p.product_sku,
    p.product_name,
    p.product_type,
    l.type_label,
    l.menu_section,
    p.product_price,
    coalesce(c.unit_supply_cost, 0)                   as unit_supply_cost,
    p.product_price - coalesce(c.unit_supply_cost, 0) as unit_margin,
    coalesce(c.supply_count, 0)                       as supply_count
from products p
left join labels l on p.product_type = l.product_type
left join costs  c on p.product_sku  = c.product_sku