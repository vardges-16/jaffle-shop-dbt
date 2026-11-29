<p align="center">
  <img src="docs/logo.png" width="140" alt="Jaffle Shop Analytics logo">
</p>

<h1 align="center">Jaffle Shop Analytics</h1>

<p align="center">
  An end-to-end analytics engineering project built with <b>dbt</b> on <b>Snowflake</b>:<br>
  six years of raw café data turned into tested, documented facts and dimensions.
</p>

---

## What this project does

The Jaffle Shop is a fictional chain of six cafés selling jaffles (toasted sandwiches) and drinks. Its point-of-sale system produces **raw operational data**: amounts in cents, cryptic column names, no business logic.

This dbt project turns that raw data into **clean, analysis-ready tables**: one row per order with totals and margin, one row per customer with lifetime value, a product catalogue with unit economics, and monthly revenue per store.

```mermaid
flowchart LR
    A["Point-of-sale system"] -->|"loaded (COPY INTO)"| B[("Snowflake RAW<br/>6 raw tables")]
    B -->|"dbt: staging → intermediate → marts"| C[("Snowflake ANALYTICS<br/>facts & dimensions")]
    C --> D["Dashboards / analysts"]
```

| | |
|---|---|
| **Warehouse** | Snowflake (`RAW` for raw data, `ANALYTICS` for dbt output) |
| **Transformation** | dbt (v1, dbt platform; runs locally with dbt Core 1.11 too) |
| **Data volume** | 3,102 customers · 2.09M orders · 3.02M order items · 10 products · 65 supplies · 6 stores |
| **Time span** | 1 Sep 2016 to 30 Aug 2022 |
| **Packages** | [`dbt_utils`](https://hub.getdbt.com/dbt-labs/dbt_utils/latest/) 1.4.1 |

## Data lineage

```mermaid
flowchart LR
    subgraph sources["Sources · raw.jaffle_shop"]
        s1[customers]; s2[orders]; s3[order_items]; s4[products]; s5[supplies]; s6[stores]
    end
    subgraph staging["Staging · views"]
        st1[stg_customers]; st2[stg_orders]; st3[stg_order_items]; st4[stg_products]; st5[stg_supplies]; st6[stg_stores]
    end
    subgraph intermediate["Intermediate · ephemeral"]
        i1[int_order_items_enriched]; i2[int_orders_summarized]
    end
    subgraph marts["Marts · tables"]
        f1[fct_orders]; f2[fct_order_items]; d1[dim_customers]; d2[dim_products]; d3[dim_stores]; d4[dim_dates]; a1[agg_store_monthly_revenue]
    end
    seed[(seed: product_type_labels)]
    s1-->st1; s2-->st2; s3-->st3; s4-->st4; s5-->st5; s6-->st6
    st3-->i1; st2-->i1; st4-->i1; st5-->i1
    i1-->i2; i1-->f2
    st2-->f1; i2-->f1
    st1-->d1; f1-->d1
    st4-->d2; st5-->d2; seed-->d2
    st6-->d3; f1-->d3
    f1-->a1
```

## Models at a glance

| Layer | Model | Grain (one row per…) | Materialization |
|---|---|---|---|
| Staging | `stg_customers` | customer | view |
| Staging | `stg_orders` | order (amounts in dollars) | view |
| Staging | `stg_order_items` | order item | view |
| Staging | `stg_products` | product | view |
| Staging | `stg_supplies` | supply × product | view |
| Staging | `stg_stores` | store | view |
| Intermediate | `int_order_items_enriched` | order item, with order, product and cost | ephemeral |
| Intermediate | `int_orders_summarized` | order, with item mix and cost | ephemeral |
| Marts · core | `fct_orders` | order | table |
| Marts · core | `fct_order_items` | order item | **incremental (merge)** |
| Marts · core | `dim_customers` | customer | table |
| Marts · core | `dim_products` | product | table |
| Marts · core | `dim_stores` | store | table |
| Marts · core | `dim_dates` | calendar day (2016–2030) | table |
| Marts · finance | `agg_store_monthly_revenue` | store × month | **incremental (microbatch)** |

Full column-level documentation: **[docs/models.md](docs/models.md)**.

## Project structure

```text
jaffle-shop-dbt/
├── dbt_project.yml              # project settings + folder-level defaults
├── packages.yml                 # dbt_utils dependency
├── package-lock.yml             # exact package versions (committed)
├── macros/
│   └── cents_to_dollars.sql     # (x / 100)::numeric(16,2)
├── models/
│   ├── staging/                 # 1:1 with raw tables, rename/cast only (views)
│   │   ├── _jaffle_shop__sources.yml   # raw tables, freshness, source tests
│   │   ├── _jaffle_shop__models.yml    # staging tests
│   │   └── stg_*.sql
│   ├── intermediate/            # reusable joins/aggregations (ephemeral)
│   └── marts/
│       ├── core/                # fct_ / dim_ tables for analysts
│       └── finance/             # aggregates
├── seeds/product_type_labels.csv
├── setup/snowflake_setup.sql    # recreate the raw data from scratch
└── docs/                        # architecture, models, setup, conventions
```

## Run it

**Prerequisites:** a Snowflake account with the raw data loaded (run [`setup/snowflake_setup.sql`](setup/snowflake_setup.sql)) and either the dbt platform or dbt Core 1.11 with `dbt-snowflake`.

```bash
dbt deps                       # install dbt_utils
dbt seed                       # load product_type_labels
dbt source freshness           # check raw data age
dbt build                      # build + test everything in DAG order
dbt build --select staging     # just one layer
dbt build --select +fct_orders # a model and everything upstream
```

Step-by-step setup (Snowflake, dbt platform, local CLI): **[docs/setup.md](docs/setup.md)**.

## Testing

| Where | Tests |
|---|---|
| Sources | `unique` + `not_null` on every raw key; freshness on `customers` and `orders` (warn 24h, error 48h) |
| Staging | `unique` + `not_null` on every primary key; `relationships` (orders → customers, order items → orders); `accepted_values` on product type |

Marts tests, unit tests, contracts and docs are on the roadmap below.

## Design decisions

- **Layered modeling.** Only staging reads `source()`. Everything else uses `ref()`, so the lineage is complete and the build order is automatic.
- **Money as fixed-point dollars.** Cents are converted once, in staging, through the `cents_to_dollars` macro (`numeric(16,2)`), never as floats.
- **Surrogate key for supplies.** A supply id repeats across products, so `stg_supplies` builds `supply_key` from `(id, sku)` with `dbt_utils.generate_surrogate_key`.
- **Incremental where it pays.** `fct_order_items` (3M rows) merges only a 3-day lookback window on `order_item_id`. `agg_store_monthly_revenue` uses microbatch (monthly batches, `lookback=1`), with `fct_orders` declaring `event_time='ordered_at'`.
- **Ephemeral intermediates.** Shared logic without clutter in the warehouse.

More: **[docs/architecture.md](docs/architecture.md)** · **[docs/conventions.md](docs/conventions.md)**

## Roadmap

- [x] Sources, freshness and source tests
- [x] Staging layer (6 models) with key and relationship tests
- [x] Intermediate models, facts, dimensions, seed, date spine
- [x] Incremental (merge) and microbatch models
- [ ] Snapshots (product price history), custom schemas, grants, hooks
- [ ] Marts tests, custom generic and singular tests, unit tests
- [ ] dbt docs, persisted descriptions, exposures
- [ ] Model contracts, versions, access groups
- [ ] Analyses, cohort model, Python model, Semantic Layer metrics
- [ ] Production environment, nightly job, CI on pull requests

## About

Built as a hands-on learning project while preparing for the **dbt Analytics Engineering certification**. Data: dbt Labs' public Jaffle Shop dataset.
