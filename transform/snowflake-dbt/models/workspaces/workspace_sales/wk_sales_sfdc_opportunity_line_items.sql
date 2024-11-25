{{ config(
    alias='sfdc_opportunity_line_items',
    tags=["mnpi"]
) }}

) }}


WITH source AS (

    SELECT *
    FROM {{ ref('sfdc_opportunity_line_item_source') }}

)

SELECT *
FROM source