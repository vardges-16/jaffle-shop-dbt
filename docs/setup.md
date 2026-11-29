# Setup

How to reproduce this project from scratch.

## 1. Snowflake

1. Create a Snowflake account (the trial works; choose **Enterprise** edition).
2. In a worksheet, run [`setup/snowflake_setup.sql`](../setup/snowflake_setup.sql). It creates:
   - the `TRANSFORMING` warehouse, and the `RAW` and `ANALYTICS` databases
   - the six raw tables, loaded from dbt Labs' public S3 bucket (about 2M orders)
   - the `TRANSFORMER` (dbt) and `REPORTER` (BI) roles, with grants
3. Note your account identifier:
   ```sql
   select current_organization_name() || '-' || current_account_name(), current_user();
   ```

## 2. Key-pair authentication

The dbt platform connects to Snowflake with a key pair, not a password.

1. Generate a 2048-bit RSA key pair (PKCS#8 private key).
2. Attach the public key to your user:
   ```sql
   alter user <USERNAME> set rsa_public_key = '<public key, one line, no BEGIN/END lines>';
   ```
3. Keep the private key (`-----BEGIN PRIVATE KEY-----…`) for dbt. **Never commit it.**

## 3. dbt platform

| Step | Where | Value |
|---|---|---|
| Connection | Account settings › Connections › New › Snowflake | Account `<ORG-ACCOUNT>`, Database `ANALYTICS`, Warehouse `TRANSFORMING`, Role `TRANSFORMER` |
| Repository | Account settings › Projects › *project* › Repository | this GitHub repo |
| Development environment | Orchestration › Environments › Create | Type **Development**, connection above, dbt version **v1 Latest** |
| Credentials | Your profile › Credentials › *project* | Auth **Key pair**, your username, private key, schema `dbt_<name>`, target `dev` |

Then open **Studio** and run:

```bash
dbt deps
dbt seed
dbt build
```

## 4. Local development (dbt Core)

```bash
git clone https://github.com/vardges-16/jaffle-shop-dbt.git
cd jaffle-shop-dbt
python -m venv .venv
# Windows: .venv\Scripts\Activate.ps1   macOS/Linux: source .venv/bin/activate
python -m pip install "dbt-core~=1.11.0" dbt-snowflake
```

Create `~/.dbt/profiles.yml` (outside the repo):

```yaml
default:
  target: dev
  outputs:
    dev:
      type: snowflake
      account: <ORG-ACCOUNT>
      user: <USERNAME>
      private_key_path: ~/rsa_key.p8
      role: TRANSFORMER
      warehouse: TRANSFORMING
      database: ANALYTICS
      schema: DBT_<NAME>_LOCAL
      threads: 6
```

```bash
dbt debug && dbt deps && dbt build
```

## Useful commands

| Command | What it does |
|---|---|
| `dbt build` | Seeds, models, snapshots and tests, in DAG order |
| `dbt build -s staging` | One folder |
| `dbt build -s +fct_orders` | A model and all its ancestors |
| `dbt run -s fct_order_items --full-refresh` | Rebuild an incremental model from scratch |
| `dbt run -s agg_store_monthly_revenue --event-time-start "2019-01-01" --event-time-end "2020-01-01"` | Backfill one year of microbatches |
| `dbt build --empty` | Validate SQL and schemas with zero rows |
| `dbt source freshness` | Check raw data age |
| `dbt show -s dim_customers --limit 10` | Preview rows |
| `dbt docs generate && dbt docs serve` | Docs site (local) |
