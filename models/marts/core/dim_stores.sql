{{ config(post_hook="comment on table {{ this }} is 'Built by dbt at {{ run_started_at }}'") }}
with stores as (
    select * from {{ ref('stg_stores') }}
),
orders as (
    select store_id, count(*) as lifetime_orders, sum(order_total) as lifetime_revenue,
           min(order_date) as first_order_date
    from {{ ref('fct_orders') }}
    group by store_id
)
select
    s.store_id,
    s.store_name,
    s.tax_rate,
    s.opened_date,
    o.first_order_date,
    '{{ env_var("DBT_COMPANY_NAME", "unknown") }}' as company,
    coalesce(o.lifetime_orders, 0)  as lifetime_orders,
    coalesce(o.lifetime_revenue, 0) as lifetime_revenue
from stores s
left join orders o on s.store_id = o.store_id