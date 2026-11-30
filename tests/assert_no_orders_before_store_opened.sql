-- an order can't happen before its store opened
select o.order_id, o.order_date, s.opened_date
from {{ ref('fct_orders') }} o
join {{ ref('dim_stores') }} s on o.store_id = s.store_id
where o.order_date < s.opened_date