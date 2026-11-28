with source as (
    select * from {{ source('jaffle_shop', 'customers') }}
),
renamed as (
    select
        id   as customer_id,
        name as customer_name,
        _loaded_at
    from source
)
select * from renamed