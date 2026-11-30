with customers as (
    select * from {{ ref('stg_customers') }}
),
orders as (
    select * from {{ ref('fct_orders') }}
),
customer_orders as (
    select
        customer_id,
        min(ordered_at)   as first_ordered_at,
        max(ordered_at)   as last_ordered_at,
        count(*)          as lifetime_orders,
        sum(order_total)  as lifetime_spend,
        sum(order_margin) as lifetime_margin
    from orders
    group by customer_id
)
select
    c.customer_id,
    c.customer_name,
    co.first_ordered_at,
    co.last_ordered_at,
    coalesce(co.lifetime_orders, 0) as lifetime_orders,
    coalesce(co.lifetime_spend, 0)  as lifetime_spend,
    coalesce(co.lifetime_margin, 0) as lifetime_margin,
    case
        when coalesce(co.lifetime_orders, 0) = 0 then 'prospect'
        when co.lifetime_orders = 1 then 'new'
        else 'returning'
    end as customer_type
from customers c
left join customer_orders co on c.customer_id = co.customer_id