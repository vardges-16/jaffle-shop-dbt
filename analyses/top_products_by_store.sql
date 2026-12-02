with items as (
    select * from {{ ref('fct_order_items') }}
),
ranked as (
    select
        store_id,
        product_name,
        count(*)          as units_sold,
        sum(gross_margin) as margin,
        rank() over (partition by store_id order by count(*) desc) as rnk
    from items
    group by 1, 2
)
select s.store_name, r.product_name, r.units_sold, r.margin
from ranked r
join {{ ref('dim_stores') }} s on r.store_id = s.store_id
where r.rnk <= 3
order by s.store_name, r.rnk