-- =====================================================================
-- Jaffle Shop Analytics: Snowflake setup
-- Recreates the raw data and roles this dbt project expects.
-- Run as ACCOUNTADMIN in a Snowflake worksheet.
-- =====================================================================

use role accountadmin;

-- Compute -------------------------------------------------------------
create warehouse if not exists transforming
  warehouse_size = xsmall auto_suspend = 60 auto_resume = true initially_suspended = true;
use warehouse transforming;

-- Storage -------------------------------------------------------------
create database if not exists raw;
create database if not exists analytics;
create schema if not exists raw.jaffle_shop;

-- Raw tables (amounts in cents; _loaded_at drives source freshness) -----
create or replace table raw.jaffle_shop.customers (
  id varchar, name varchar,
  _loaded_at timestamp_ltz default current_timestamp());
create or replace table raw.jaffle_shop.orders (
  id varchar, customer varchar, ordered_at timestamp_ntz, store_id varchar,
  subtotal int, tax_paid int, order_total int,
  _loaded_at timestamp_ltz default current_timestamp());
create or replace table raw.jaffle_shop.order_items (id varchar, order_id varchar, sku varchar);
create or replace table raw.jaffle_shop.products (sku varchar, name varchar, type varchar, price int, description varchar);
create or replace table raw.jaffle_shop.supplies (id varchar, name varchar, cost int, perishable boolean, sku varchar);
create or replace table raw.jaffle_shop.stores (id varchar, name varchar, opened_at timestamp_ntz, tax_rate float);

-- Load from dbt Labs' public bucket -------------------------------------
create or replace file format raw.jaffle_shop.csv_ff
  type = 'CSV' field_delimiter = ',' skip_header = 1 field_optionally_enclosed_by = '"';

copy into raw.jaffle_shop.customers (id, name)
  from 's3://dbt-tutorial-public/long_term_dataset/raw_customers.csv'
  file_format = (format_name = 'raw.jaffle_shop.csv_ff');
copy into raw.jaffle_shop.orders (id, customer, ordered_at, store_id, subtotal, tax_paid, order_total)
  from 's3://dbt-tutorial-public/long_term_dataset/raw_orders.csv'
  file_format = (format_name = 'raw.jaffle_shop.csv_ff');
copy into raw.jaffle_shop.order_items
  from 's3://dbt-tutorial-public/long_term_dataset/raw_order_items.csv'
  file_format = (format_name = 'raw.jaffle_shop.csv_ff');
copy into raw.jaffle_shop.products
  from 's3://dbt-tutorial-public/long_term_dataset/raw_products.csv'
  file_format = (format_name = 'raw.jaffle_shop.csv_ff');
copy into raw.jaffle_shop.supplies
  from 's3://dbt-tutorial-public/long_term_dataset/raw_supplies.csv'
  file_format = (format_name = 'raw.jaffle_shop.csv_ff');
copy into raw.jaffle_shop.stores
  from 's3://dbt-tutorial-public/long_term_dataset/raw_stores.csv'
  file_format = (format_name = 'raw.jaffle_shop.csv_ff');

-- Roles: dbt reads RAW, owns ANALYTICS; REPORTER reads marts ------------
create role if not exists transformer;
create role if not exists reporter;

grant usage on warehouse transforming to role transformer;
grant usage on warehouse transforming to role reporter;

grant usage on database raw to role transformer;
grant usage on schema raw.jaffle_shop to role transformer;
grant select on all tables in schema raw.jaffle_shop to role transformer;
grant select on future tables in schema raw.jaffle_shop to role transformer;

grant usage, create schema on database analytics to role transformer;
grant usage on database analytics to role reporter;

set me = current_user();
grant role transformer to user identifier($me);
grant role reporter to user identifier($me);
grant role transformer to role sysadmin;

-- Verify ------------------------------------------------------------------
select 'customers' t, count(*) n from raw.jaffle_shop.customers union all
select 'orders', count(*) from raw.jaffle_shop.orders union all
select 'order_items', count(*) from raw.jaffle_shop.order_items union all
select 'products', count(*) from raw.jaffle_shop.products union all
select 'supplies', count(*) from raw.jaffle_shop.supplies union all
select 'stores', count(*) from raw.jaffle_shop.stores;
