# Architecture

## Platforms and their roles

```mermaid
flowchart LR
    GH["GitHub<br/>code + pull requests"] <-->|"read / commit"| DBT["dbt platform<br/>Studio · environments · jobs"]
    DBT -->|"sends compiled SQL"| SF[("Snowflake<br/>RAW → ANALYTICS")]
```

| Component | Role |
|---|---|
| **GitHub** | Source of truth for the dbt project. All changes go through feature branches and pull requests. |
| **dbt platform** | Studio (development IDE), Development environment (per-developer credentials and schema), deployment environments and jobs. |
| **Snowflake** | Stores raw and modeled data, and executes every query. |

## Snowflake layout

| Object | Name | Purpose |
|---|---|---|
| Warehouse | `TRANSFORMING` (X-Small, auto-suspend 60s) | Compute for dbt |
| Database | `RAW`, schema `JAFFLE_SHOP` | Untouched loaded data. dbt only reads it. |
| Database | `ANALYTICS` | Everything dbt builds |
| Role | `TRANSFORMER` | dbt's role: reads RAW, owns objects in ANALYTICS |
| Role | `REPORTER` | Read-only role for BI consumers |

**Schemas in ANALYTICS:** each developer builds into a personal schema (for example `DBT_VARDGES`), set in their dbt credentials, so development never touches production.

## Layers

```mermaid
flowchart LR
    S["Sources<br/>raw tables"] --> ST["Staging<br/>views"] --> I["Intermediate<br/>ephemeral"] --> M["Marts<br/>tables / incremental"] --> C["Consumers"]
```

| Layer | Rules | Materialization |
|---|---|---|
| **Sources** | Declared in YAML with freshness and key tests. Never modified. | n/a |
| **Staging** | One model per source table. Rename, cast, convert units, derive simple flags. **No joins, no aggregations.** The only layer allowed to call `source()`. | view |
| **Intermediate** | Reusable joins and grain changes used by more than one mart. | ephemeral |
| **Marts** | Business entities at a clear grain: `fct_` (events), `dim_` (entities), `agg_` (pre-aggregated). Organised by domain (`core/`, `finance/`). | table, or incremental for large models |

Defaults are set per folder in `dbt_project.yml`:

```yaml
models:
  jaffle_shop:
    staging:      { +materialized: view }
    intermediate: { +materialized: ephemeral }
    marts:        { +materialized: table }
```

Individual models override them with `{{ config(...) }}`, because the most specific config wins.

## Incremental strategy

| Model | Why incremental | Strategy | Details |
|---|---|---|---|
| `fct_order_items` | 3M rows; only recent rows change | `merge` on `order_item_id` | 3-day lookback on `ordered_at` for late-arriving rows. Merge makes the overlap idempotent. Rebuild with `--full-refresh` after logic changes. |
| `agg_store_monthly_revenue` | Time-sliced aggregate; easy backfills | `microbatch` | Monthly batches from 2016-01-01, `lookback=1`. Reads `fct_orders` filtered per batch through `event_time`. Backfill with `--event-time-start/--event-time-end`. |

## Data quality

- **Source tests** catch problems in raw data before anything is transformed.
- **Primary-key tests** (`unique` + `not_null`) on every staging model.
- **Referential tests** (`relationships`) between orders, customers and order items.
- **Freshness**: warn after 24h, error after 48h, on tables with a load timestamp.
- `dbt build` runs each model's tests immediately after building it, and skips downstream models if a test fails.

## Deployment (planned)

| Environment | Type | Target | dbt version | Purpose |
|---|---|---|---|---|
| Development | Development | `dev` | v1 Latest | Per-developer work in Studio |
| Production | Deployment › Production | `prod` | v1 Latest | Nightly job: `dbt source freshness` → `dbt build` → docs |
| CI | CI job on PRs | temporary PR schema | v1 Latest | `dbt build -s state:modified+`, deferring to Production |
