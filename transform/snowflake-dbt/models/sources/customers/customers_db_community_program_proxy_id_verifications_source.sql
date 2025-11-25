WITH source AS (

  SELECT *
  FROM {{ source('customers', 'customers_db_community_program_proxy_id_verifications') }}
  -- For records with same updated_at (duplicate loads of same data state), keep first arrival 
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC, _uploaded_at ASC) = 1

),

renamed AS (

  SELECT
    id::NUMBER                    AS community_program_proxy_id_verification_id,
    community_program_id::NUMBER  AS community_program_id,
    user_id::NUMBER               AS user_id,
    verified_at::TIMESTAMP        AS verified_at,
    created_at::TIMESTAMP         AS created_at,
    updated_at::TIMESTAMP         AS updated_at
  FROM source

)

SELECT *
FROM renamed
