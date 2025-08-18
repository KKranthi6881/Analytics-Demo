{{ config({
    "alias": "customers_db_trials_snapshots",
    })
}}

WITH source AS (

    SELECT *
    FROM {{ source('snapshots', 'customers_db_trials_snapshots') }}

), renamed AS (

    SELECT
      dbt_scd_id::VARCHAR                        AS trial_snapshot_id,
      id::NUMBER                                 AS trial_id,
      NULLIF(gl_namespace_id::VARCHAR, '')       AS gitlab_namespace_id,
      NULLIF(gl_namespace_name, '')::VARCHAR     AS gitlab_namespace_name,
      trial_account_id::NUMBER                   AS trial_account_id,
      quantity::NUMBER                           AS quantity,
      product_rate_plan_id::VARCHAR              AS product_rate_plan_id,
      subscription_name::VARCHAR                 AS subscription_name,
      CASE 
        WHEN trial_type IS NOT NULL THEN trial_type::INTEGER  -- Preserve existing non-NULL trial_types first
        WHEN product_rate_plan_id = 'ultimate-saas-trial-plan-id' THEN 1
        WHEN product_rate_plan_id = 'saas-gitlab-duo-pro-trial-plan-id' THEN 2
        WHEN product_rate_plan_id = 'saas-gitlab-duo-enterprise-trial-plan-id' THEN 3
        WHEN product_rate_plan_id = 'ultimate-saas-trial-paid-customer-plan-id' THEN 4
        WHEN product_rate_plan_id = 'ultimate-saas-trial-w-duo-enterprise-trial-plan-id' THEN 5
        WHEN product_rate_plan_id = 'ultimate-saas-trial-paid-customer-w-duo-enterprise-trial-plan-id' THEN 6
        WHEN product_rate_plan_id = 'premium-saas-trial-plan-id' THEN 7
        WHEN trial_type IS NOT NULL THEN trial_type  -- Preserve existing non-NULL trial_types
        ELSE NULL  -- Handle any other scenarios
      END::INTEGER                               AS trial_type,

      CASE
        WHEN product_rate_plan_id = 'ultimate-saas-trial-plan-id' THEN 'Ultimate/Premium'
        WHEN product_rate_plan_id = 'saas-gitlab-duo-pro-trial-plan-id' THEN 'DuoPro'
        WHEN product_rate_plan_id IN ('saas-gitlab-duo-enterprise-trial-plan-id', 
                                      'ultimate-saas-trial-w-duo-enterprise-trial-plan-id', 
                                      'ultimate-saas-trial-paid-customer-w-duo-enterprise-trial-plan-id') THEN 'Duo Enterprise'
        WHEN product_rate_plan_id = 'ultimate-saas-trial-paid-customer-plan-id' THEN 'Ultimate on Premium'
        WHEN product_rate_plan_id = 'premium-saas-trial-plan-id' THEN 'Premium'
        ELSE NULL  -- Handle any other scenarios
      END                                        AS trial_type_name,
      start_date::DATE                           AS start_date,
      end_date::DATE                             AS end_date,
      created_at::TIMESTAMP                      AS created_at,
      updated_at::TIMESTAMP                      AS updated_at,
      "DBT_VALID_FROM"::TIMESTAMP                AS valid_from,
      "DBT_VALID_TO"::TIMESTAMP                  AS valid_to
    FROM source

)

SELECT *
FROM renamed