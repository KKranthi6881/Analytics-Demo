{{ config(
    tags=["mnpi", "six_hourly"]
) }}

WITH source AS (

  SELECT
    opportunity.*
    
  FROM {{ source('salesforce', 'opportunitylineitem') }} AS opportunity

),

renamed AS (

  
  SELECT *
    

  FROM source
)

SELECT *
FROM renamed
limit 10