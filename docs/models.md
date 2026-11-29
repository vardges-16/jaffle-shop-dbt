# Model reference

Every model in the project: what it represents, its grain, where it comes from, and what each column means.

**Contents:** [Sources](#sources) · [Staging](#staging) · [Intermediate](#intermediate) · [Marts: core](#marts--core) · [Marts: finance](#marts--finance) · [Seeds](#seeds) · [Macros](#macros)

---

## Sources

Declared in `models/staging/_jaffle_shop__sources.yml`. Location: **`RAW.JAFFLE_SHOP`**.

| Table | Rows | Key | Freshness | Notes |
|---|---:|---|---|---|
| `customers` | 3,102 | `id` (tested) | warn 24h / error 48h on `_loaded_at` | |
| `orders` | 2,088,006 | `id` (tested) | warn 24h / error 48h on `_loaded_at` | amounts in **cents** |
| `order_items` | 3,024,215 | `id` (tested) | n/a | |
| `products` | 10 | `sku` (tested) | n/a | 5 jaffles, 5 beverages; price in cents |
| `supplies` | 65 | `(id, sku)` | n/a | a supply id repeats across products |
| `stores` | 6 | `id` (tested) | n/a | Brooklyn, Chicago, Los Angeles, New Orleans, Philadelphia, San Francisco |

---

## Staging

Location: `models/staging/`. Materialization: **view**. One model per source table, with renames, casts and unit conversion only. Tests are in `_jaffle_shop__models.yml`.

### `stg_customers`
One row per **customer**.

| Column | Description |
|---|---|
| `customer_id` | Primary key (from `id`). Tested `unique`, `not_null`. |
| `customer_name` | Customer's name. |
| `_loaded_at` | When the row was loaded into RAW. |

### `stg_orders`
One row per **order**. Amounts converted from cents to dollars with `cents_to_dollars`.

| Column | Description |
|---|---|
| `order_id` | Primary key. Tested `unique`, `not_null`. |
| `customer_id` | FK to `stg_customers` (from `customer`). Tested `not_null`, `relationships`. |
| `store_id` | FK to `stg_stores`. |
| `ordered_at` | Order timestamp. |
| `subtotal` | Pre-tax amount, dollars. |
| `tax_paid` | Tax, dollars. |
| `order_total` | `subtotal + tax_paid`, dollars. |
| `_loaded_at` | Load timestamp. |

### `stg_order_items`
One row per **order line item**.

| Column | Description |
|---|---|
| `order_item_id` | Primary key. Tested `unique`, `not_null`. |
| `order_id` | FK to `stg_orders`. Tested `relationships`. |
| `product_sku` | FK to `stg_products` (from `sku`). |

### `stg_products`
One row per **product**.

| Column | Description |
|---|---|
| `product_sku` | Primary key. Tested `unique`, `not_null`. |
| `product_name`, `product_description` | Menu name and description. |
| `product_type` | `jaffle` or `beverage`. Tested `accepted_values`. |
| `product_price` | Price in dollars. |
| `is_food_item` / `is_drink_item` | Boolean flags derived from `product_type`. |

### `stg_supplies`
One row per **supply × product** (a supply such as "bread" is used by several products).

| Column | Description |
|---|---|
| `supply_key` | Surrogate primary key: `dbt_utils.generate_surrogate_key(['id','sku'])`. Tested `unique`, `not_null`. |
| `supply_id` | Supply identifier (not unique on its own). |
| `product_sku` | The product this supply is used in. |
| `supply_name` | Supply description. |
| `supply_cost` | Cost per product unit, dollars. |
| `is_perishable` | Whether the supply is perishable. |

### `stg_stores`
One row per **store**.

| Column | Description |
|---|---|
| `store_id` | Primary key. Tested `unique`, `not_null`. |
| `store_name` | City name. |
| `tax_rate` | Local sales tax rate. |
| `opened_date` | Date the store opened. |

---

## Intermediate

Location: `models/intermediate/`. Materialization: **ephemeral** (inlined as CTEs, no warehouse object).

### `int_order_items_enriched`
One row per **order item**, joined to its order, product and summed supply cost.
Upstream: `stg_order_items`, `stg_orders`, `stg_products`, `stg_supplies`.

| Column | Description |
|---|---|
| `order_item_id`, `order_id`, `customer_id`, `store_id`, `ordered_at` | Keys and order context. |
| `product_sku`, `product_name`, `product_type`, `is_food_item`, `is_drink_item` | Product attributes. |
| `product_price` | Selling price, dollars. |
| `supply_cost` | Sum of all supply costs for the product (0 if none). |
| `gross_margin` | `product_price - supply_cost`. |

Supplies are aggregated to one row per product **before** the join, which prevents fan-out.

### `int_orders_summarized`
One row per **order**: item mix and cost, aggregated from `int_order_items_enriched`.

| Column | Description |
|---|---|
| `order_id` | Key. |
| `item_count` | Number of items. |
| `food_item_count` / `drink_item_count` | Items by type. |
| `order_supply_cost` | Total supply cost of the order. |
| `order_gross_margin` | Total item-level margin. |

---

## Marts · core

Location: `models/marts/core/`. Materialization: **table** unless noted.

### `fct_orders`
One row per **order** (2,088,006 rows). Config: `event_time='ordered_at'`, which lets microbatch models and `--sample` filter it by time.
Upstream: `stg_orders`, `int_orders_summarized`.

| Column | Description |
|---|---|
| `order_id` | Primary key. |
| `customer_id`, `store_id` | Foreign keys. |
| `ordered_at` / `order_date` | Timestamp, and its date (joins to `dim_dates`). |
| `subtotal`, `tax_paid`, `order_total` | Dollars. |
| `item_count`, `food_item_count`, `drink_item_count` | Item mix (0 if none). |
| `order_supply_cost` | Supply cost of all items. |
| `order_margin` | `subtotal - order_supply_cost` (excludes tax). |

### `fct_order_items`
One row per **order item** (3,024,216 rows). **Incremental**:

| Setting | Value |
|---|---|
| Strategy | `merge` on `unique_key = order_item_id` |
| Filter | `ordered_at >= max(ordered_at) - 3 days` (lookback catches late rows; merge prevents duplicates) |
| `on_schema_change` | `append_new_columns` |

Columns: same as `int_order_items_enriched`.

### `dim_customers`
One row per **customer** (3,102 rows). Upstream: `stg_customers`, `fct_orders`.

| Column | Description |
|---|---|
| `customer_id` | Primary key. |
| `customer_name` | Name. |
| `first_ordered_at` / `last_ordered_at` | First and most recent order. |
| `lifetime_orders` | Number of orders (0 for prospects). |
| `lifetime_spend` | Sum of `order_total`. |
| `lifetime_margin` | Sum of `order_margin`. |
| `customer_type` | `prospect` (0 orders), `new` (1), `returning` (2+). |

### `dim_products`
One row per **product** (10 rows). Upstream: `stg_products`, `stg_supplies`, seed `product_type_labels`.

| Column | Description |
|---|---|
| `product_sku` | Primary key. |
| `product_name`, `product_type` | Attributes. |
| `type_label`, `menu_section` | Friendly labels from the seed. |
| `product_price` | Dollars. |
| `unit_supply_cost` | Summed supply cost per unit. |
| `unit_margin` | `product_price - unit_supply_cost`. |
| `supply_count` | Number of supplies used. |

### `dim_stores`
One row per **store** (6 rows). Upstream: `stg_stores`, `fct_orders`.

| Column | Description |
|---|---|
| `store_id` | Primary key. |
| `store_name`, `tax_rate`, `opened_date` | Attributes. |
| `first_order_date` | First order at the store. |
| `lifetime_orders`, `lifetime_revenue` | Totals. |

### `dim_dates`
One row per **calendar day**, 2016-01-01 to 2030-12-31 (5,479 rows). Built with `dbt_utils.date_spine`.

| Column | Description |
|---|---|
| `date_day` | Primary key. |
| `year`, `quarter`, `month`, `month_name` | Calendar parts. |
| `day_of_week` (ISO 1=Mon…7=Sun), `day_name` | Weekday. |
| `is_weekend` | Saturday or Sunday. |

---

## Marts · finance

### `agg_store_monthly_revenue`
One row per **store × month** (543 rows). **Incremental, microbatch**:

| Setting | Value |
|---|---|
| `event_time` | `order_month` |
| `begin` | `2016-01-01` |
| `batch_size` | `month` |
| `lookback` | 1 (re-processes the previous month each run) |

| Column | Description |
|---|---|
| `store_id` | Store. |
| `order_month` | First day of the month. |
| `orders` | Number of orders. |
| `revenue` | Sum of `order_total`. |
| `margin` | Sum of `order_margin`. |

Upstream `fct_orders` is filtered to each batch's month automatically, through its `event_time`.

---

## Seeds

### `product_type_labels`
Maps `product_type` to display labels. Columns: `product_type`, `type_label`, `menu_section`. Rows: `jaffle` → "Jaffle (toasted sandwich)" / Food; `beverage` → "Beverage" / Drinks.

---

## Macros

### `cents_to_dollars(column_name, scale=2)`
Compiles to `(column_name / 100)::numeric(16, scale)`. Used in `stg_orders`, `stg_products` and `stg_supplies`.

```sql
{{ cents_to_dollars('subtotal') }}      -- (subtotal / 100)::numeric(16, 2)
{{ cents_to_dollars('price', 4) }}      -- (price / 100)::numeric(16, 4)
```
