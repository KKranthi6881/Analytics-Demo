WITH source AS (

  SELECT *
  FROM {{ source('customers', 'customers_db_trials') }}
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC) = 1
)

SELECT * 
FROM source
    
