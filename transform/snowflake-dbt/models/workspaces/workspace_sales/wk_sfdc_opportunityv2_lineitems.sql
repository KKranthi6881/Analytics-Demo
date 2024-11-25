WITH source AS (

    SELECT *
    FROM {{ ref('sfdc_opportunityv2_lineitem_source') }}

)

SELECT *
FROM source