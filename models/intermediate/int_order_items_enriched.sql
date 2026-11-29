with order_items as (
    select * from {{ ref('stg_order_items') }}
),
orders as (
    select order_id, customer_id, store_id, ordered_at from {{ ref('stg_orders') }}
),
products as (
    select * from {{ ref('stg_products') }}
),
supply_costs as (
    select product_sku, sum(supply_cost) as supply_cost
    from {{ ref('stg_supplies') }}
    group by product_sku
),
joined as (
    select
        oi.order_item_id,
        oi.order_id,
        o.customer_id,
        o.store_id,
        o.ordered_at,
        oi.product_sku,
        p.product_name,
        p.product_type,
        p.is_food_item,
        p.is_drink_item,
        p.product_price,
        coalesce(sc.supply_cost, 0)                   as supply_cost,
        p.product_price - coalesce(sc.supply_cost, 0) as gross_margin
    from order_items oi
    join orders   o on oi.order_id   = o.order_id
    join products p on oi.product_sku = p.product_sku
    left join supply_costs sc on oi.product_sku = sc.product_sku
)
select * from joined