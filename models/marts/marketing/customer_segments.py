import snowflake.snowpark.functions as F


def model(dbt, session):
    dbt.config(materialized="table")

    customers = dbt.ref("dim_customers")       # a Snowpark DataFrame, not pandas

    return customers.select(
        F.col("customer_id"),
        F.col("lifetime_orders"),
        F.col("lifetime_spend"),
        F.when(F.col("lifetime_spend") >= 500, F.lit("vip"))
         .when(F.col("lifetime_orders") >= 5, F.lit("loyal"))
         .when(F.col("lifetime_orders") >= 1, F.lit("casual"))
         .otherwise(F.lit("prospect"))
         .alias("segment"),
    )