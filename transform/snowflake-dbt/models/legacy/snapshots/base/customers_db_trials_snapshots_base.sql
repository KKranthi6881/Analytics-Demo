{{ config({
    "alias": "customers_db_trials_snapshots",
    })
}}

WITH source AS (

    SELECT *
    FROM {{ source('snapshots', 'customers_db_trials_snapshots') }}

), renamed AS (

    SELECT DISTINCT
      dbt_scd_id::VARCHAR                        AS trial_snapshot_id,
      id::NUMBER                                 AS trial_id,
      NULLIF(gl_namespace_id, '')::VARCHAR       AS gitlab_namespace_id,
      NULLIF(gl_namespace_name, '')::VARCHAR     AS gitlab_namespace_name,
      trial_account_id::NUMBER                   AS trial_account_id,
      quantity::NUMBER                           AS quantity,
      product_rate_plan_id::VARCHAR              AS product_rate_plan_id,
      subscription_name::VARCHAR                 AS subscription_name,
      -- Map trial types for all trials, including historical data per this mapping: https://gitlab.com/gitlab-data/analytics/-/issues/21199#trial-type-to-product-mapping
      -- Context:
        -- 1. trial_type column was added to the customer_db_orders table on 2024-12-13, which was then added to the customer_db_trials table on 2025-08-12
        -- 2. Engineering team performed a backfill for the trial_type column, but snapshot records still require manual mapping to map subsequent changes to the trial_type column
        -- 3. For ex - Free trials (product_rate_plan_id = 'free-plan-id') initially had NULL trial_type
        -- 4. When these trials converted to paid plans, the trial_type remained NULL in the snapshot
        -- 5. This manual mapping ensures consistency across all historical and current data, addressing gaps left by the backfill process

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