WITH source AS (

  SELECT *
  FROM {{ ref('customers_db_trials_snapshots') }}

),

renamed AS (

  SELECT
    dbt_scd_id::VARCHAR                                        AS trial_snapshot_id,
    id::NUMBER                                                 AS trial_id,
    NULLIF(gl_namespace_id::VARCHAR, '')                       AS gitlab_namespace_id,
    NULLIF(gl_namespace_name, '')::VARCHAR                     AS gitlab_namespace_name,
    trial_account_id::NUMBER                                   AS trial_account_id,
    quantity::NUMBER                                           AS quantity,
    product_rate_plan_id::VARCHAR                              AS product_rate_plan_id,
    subscription_name::VARCHAR                                 AS subscription_name,
    {{ map_trial_type('product_rate_plan_id', 'trial_type') }} AS trial_type,
    {{ map_trial_type_name('product_rate_plan_id') }}          AS trial_type_name,
    start_date::DATE                                           AS start_date,
    end_date::DATE                                             AS end_date,
    created_at::TIMESTAMP                                      AS created_at,
    updated_at::TIMESTAMP                                      AS updated_at,
    "DBT_VALID_FROM"::TIMESTAMP                                AS valid_from,
    "DBT_VALID_TO"::TIMESTAMP                                  AS valid_to
  FROM source

)

SELECT *
FROM renamed
