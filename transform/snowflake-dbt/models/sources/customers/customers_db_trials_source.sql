WITH source AS (

  SELECT *
  FROM {{ source('customers', 'customers_db_trials') }}
  -- For records with same updated_at (duplicate loads of same data state), keep first arrival 
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC, _uploaded_at ASC) = 1

),

renamed AS (

  SELECT
    id::NUMBER                             AS id,
    trial_account_id::NUMBER               AS trial_account_id,
    NULLIF(gl_namespace_id::VARCHAR, '')   AS gitlab_namespace_id,
    NULLIF(gl_namespace_name, '')::VARCHAR AS gitlab_namespace_name,
    quantity::NUMBER                       AS quantity,
    product_rate_plan_id::VARCHAR          AS product_rate_plan_id,
    subscription_name::VARCHAR             AS subscription_name,
    trial_type::INTEGER                    AS trial_type,
    start_date::DATE                       AS start_date,
    end_date::DATE                         AS end_date,
    created_at::TIMESTAMP                  AS created_at,
    updated_at::TIMESTAMP                  AS updated_at
  FROM source

)

SELECT *
FROM renamed
