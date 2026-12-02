# Jaffle Shop Analytics (dbt + Snowflake)

End-to-end analytics engineering project built with **dbt (v1)** on **Snowflake**,
developed in the dbt platform and deployed with jobs and CI.

## What's inside
| Layer | Models | Highlights |
|---|---|---|
| Staging | 6 views | sources with freshness, cents to dollars macro, surrogate keys |
| Intermediate | 2 ephemeral | reusable order-item enrichment |
| Marts | facts, dims, aggregates | incremental merge, microbatch, contracts, versions, Python (Snowpark) |
| Snapshots | snap_products | SCD2 on price and name (check strategy) |
| Tests | 40+ | generic, dbt_utils, singular, custom generic, unit tests |
| Semantic Layer | revenue, orders, AOV, margin % | MetricFlow time spine |

## Lineage
sources → staging → intermediate → marts → exposure (executive dashboard)

## Run it yourself
1. Load the raw data into Snowflake (see `setup/snowflake_setup.sql`).
2. `dbt deps && dbt build`

## Deployment
- **Nightly build**: source freshness, `dbt build`, docs
- **CI**: `dbt build -s state:modified+` with deferral to production, required on PRs
- **Merge job**: deploys changed models on merge to main

## Conventions
stg_ / int_ / fct_ / dim_ / agg_ prefixes; one staging model per source table;
only staging selects from sources; marts are tables, staging views, intermediates ephemeral.