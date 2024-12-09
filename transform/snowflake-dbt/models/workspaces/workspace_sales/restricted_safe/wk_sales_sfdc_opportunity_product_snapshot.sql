{{ config(
    tags=["mnpi"]
) }}

WITH source AS (

    SELECT *
    FROM {{ ref('sfdc_opportunity_product_snapshots_source') }}

)

SELECT *
FROM source