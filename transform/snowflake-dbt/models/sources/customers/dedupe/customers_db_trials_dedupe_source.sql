WITH source AS (

  SELECT *
  FROM {{ source('customers', 'customers_db_trials') }}
  -- For records with same updated_at (duplicate loads of same data state), keep first arrival 
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC, _uploaded_at ASC) = 1
)

SELECT *
FROM source
