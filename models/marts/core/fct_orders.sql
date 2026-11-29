{{ config(event_time='ordered_at') }}
with orders as (
    select * from {{ ref('stg_orders') }}
),
summary as (
    select * from {{ ref('int_orders_summarized') }}
),
final as (
    select
        o.order_id,
        o.customer_id,
        o.store_id,
        o.ordered_at,
        o.ordered_at::date                          as order_date,
        o.subtotal,
        o.tax_paid,
        o.order_total,
        coalesce(s.item_count, 0)                   as item_count,
        coalesce(s.food_item_count, 0)              as food_item_count,
        coalesce(s.drink_item_count, 0)             as drink_item_count,
        coalesce(s.order_supply_cost, 0)            as order_supply_cost,
        o.subtotal - coalesce(s.order_supply_cost, 0) as order_margin
    from orders o
    left join summary s on o.order_id = s.order_id
)
select * from final