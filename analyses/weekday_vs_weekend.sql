select d.is_weekend, count(*) as orders, round(avg(o.order_total), 2) as avg_ticket
from {{ ref('fct_orders') }} o
join {{ ref('dim_dates') }} d on o.order_date = d.date_day
group by 1