{{ config(
    tags=["product", "mnpi_exception"],
    snowflake_warehouse="lab_transforming_xl"
) }}

SELECT *
FROM {{ ref('subscription_product_usage_data') }}
