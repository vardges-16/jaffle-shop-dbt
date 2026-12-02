with orders as (
    select customer_id, date_trunc('month', ordered_at) as order_month
    from {{ ref('fct_orders') }}
),
firsts as (
    select customer_id, min(order_month) as cohort_month
    from orders group by 1
),
activity as (
    select distinct f.cohort_month, o.customer_id,
           datediff('month', f.cohort_month, o.order_month) as months_since_first
    from orders o join firsts f on o.customer_id = f.customer_id
)
select
    cohort_month,
    months_since_first,
    count(distinct customer_id) as active_customers,
    round(count(distinct customer_id)
          / max(count(distinct customer_id)) over (partition by cohort_month), 4) as retention_rate
from activity
group by 1, 2