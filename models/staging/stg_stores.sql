with source as (
    select * from {{ source('jaffle_shop', 'stores') }}
)
select
    id                 as store_id,
    name               as store_name,
    tax_rate,
    opened_at::date    as opened_date
from source