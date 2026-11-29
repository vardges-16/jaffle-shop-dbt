# Conventions

## Naming

| Thing | Convention | Example |
|---|---|---|
| Staging model | `stg_<entity>` (larger projects: `stg_<source>__<entity>`) | `stg_orders` |
| Intermediate model | `int_<what it does>` | `int_order_items_enriched` |
| Fact | `fct_<business process>` | `fct_orders` |
| Dimension | `dim_<entity>` | `dim_customers` |
| Aggregate | `agg_<subject>_<grain>` | `agg_store_monthly_revenue` |
| Properties file | `_<folder or source>__<type>.yml` (the leading `_` sorts it first) | `_jaffle_shop__sources.yml` |
| Primary key | `<entity>_id`, or `<entity>_key` for surrogate keys | `order_id`, `supply_key` |
| Timestamps / dates | `<event>_at` / `<event>_date` | `ordered_at`, `opened_date` |
| Booleans | `is_` / `has_` | `is_food_item` |
| Money | dollars, `numeric(16,2)`, no unit suffix | `order_total` |

## SQL style

- One model = one `SELECT`. Never DDL or DML.
- Structure: **import CTEs** (`select * from {{ ref() }}`) → **logical CTEs** (one step each) → `final` CTE → `select * from final`.
- Lowercase keywords. One column per line. Trailing commas.
- Always reference other models with `ref()` and raw tables with `source()`. Never hard-code a table name.
- Aggregate *before* joining when the join would multiply rows.
- Reuse expressions through macros (`cents_to_dollars`), and reuse logic through intermediate models.

## Testing

- Every model gets `unique` + `not_null` on its primary key.
- Foreign keys get `relationships` tests where the parent is in the project.
- Categorical columns get `accepted_values`.
- Use `severity: warn` or thresholds only when a failure shouldn't stop the pipeline.

## Git workflow

1. Branch from `main`: `feature/<topic>`, `fix/<topic>`, `docs/<topic>`.
2. Commit small, logical changes with clear messages ("Add marts", "Incremental and microbatch models").
3. Run `dbt build -s state:modified+` (or the changed folder) before opening a PR.
4. Open a pull request and merge after review (and CI, once configured).
5. Never commit `target/`, `dbt_packages/`, `logs/` or any credentials or keys.
