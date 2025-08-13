WITH orders_source AS (

    SELECT *
    FROM {{ source('customers', 'customers_db_orders') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY UPDATED_AT DESC) = 1

), orders_renamed AS (

    SELECT DISTINCT
      id::NUMBER                                              AS order_id,
      customer_id::NUMBER                                     AS customer_id,
      billing_account_id::NUMBER                              AS billing_account_id,
      product_rate_plan_id::VARCHAR                           AS product_rate_plan_id,
      subscription_id::VARCHAR                                AS subscription_id,
      subscription_name::VARCHAR                              AS subscription_name,
      {{zuora_slugify("subscription_name")}}::VARCHAR         AS subscription_name_slugify,
      start_date::TIMESTAMP                                   AS order_start_date,
      end_date::TIMESTAMP                                     AS order_end_date,
      quantity::NUMBER                                        AS order_quantity,
      created_at::TIMESTAMP                                   AS order_created_at,
      updated_at::TIMESTAMP                                   AS order_updated_at,
      TRY_TO_DECIMAL(NULLIF(gl_namespace_id, ''))::VARCHAR    AS gitlab_namespace_id,
      NULLIF(gl_namespace_name, '')::VARCHAR                  AS gitlab_namespace_name,
      amendment_type::VARCHAR                                 AS amendment_type,
      trial::BOOLEAN                                          AS order_is_trial,
      last_extra_ci_minutes_sync_at::TIMESTAMP                AS last_extra_ci_minutes_sync_at,
      zuora_account_id::VARCHAR                               AS zuora_account_id,
      increased_billing_rate_notified_at::TIMESTAMP           AS increased_billing_rate_notified_at,
      'orders'                                                AS order_source, -- Indicate this comes from orders table
      _task_instance::VARCHAR                                 AS task_instance
    FROM orders_source

), trials_renamed AS (

    SELECT DISTINCT
      -- Use raw trial IDs as numbers to maintain data type consistency
      trial.id::NUMBER                                              AS order_id,
      customers.customer_id::NUMBER                                 AS customer_id,
      NULL::NUMBER                                                  AS billing_account_id, -- Not available directly in trials table
      trial.product_rate_plan_id::VARCHAR                           AS product_rate_plan_id,
      NULL::VARCHAR                                                 AS subscription_id, -- Not available in trials table
      trial.subscription_name::VARCHAR                              AS subscription_name,
      {{zuora_slugify("trial.subscription_name")}}::VARCHAR         AS subscription_name_slugify,
      trial.start_date::TIMESTAMP                                   AS order_start_date,
      trial.end_date::TIMESTAMP                                     AS order_end_date,
      trial.quantity::NUMBER                                        AS order_quantity,
      trial.created_at::TIMESTAMP                                   AS order_created_at,
      trial.updated_at::TIMESTAMP                                   AS order_updated_at,
      trial.gl_namespace_id::VARCHAR                                AS gitlab_namespace_id,
      trial.gl_namespace_name::VARCHAR                              AS gitlab_namespace_name,
      NULL::VARCHAR                                                 AS amendment_type, -- Not applicable for trials
      TRUE                                                          AS order_is_trial, -- All records in trials table are trials
      NULL::TIMESTAMP                                               AS last_extra_ci_minutes_sync_at, -- Not applicable
      NULL::VARCHAR                                                 AS zuora_account_id, -- Not available in trials table
      NULL::TIMESTAMP                                               AS increased_billing_rate_notified_at, -- Not applicable
      'trials'::VARCHAR                                             AS order_source, -- Indicate this comes from trials table
      NULL::VARCHAR                                                 AS task_instance -- Not applicable
    FROM {{ ref('customers_db_trials_source') }} AS trial
    LEFT JOIN {{ ref('customers_db_trial_accounts_source') }} AS trial_accounts
      ON trial.trial_account_id = trial_accounts.id
    LEFT JOIN {{ ref('customers_db_customers_source') }} AS customers
      ON trial_accounts.email = customers.customer_email
    -- Only include GitLab.com trials from 2025-08-12 onwards
    WHERE gl_namespace_id IS NOT NULL
      AND start_date >= '2025-08-12'

), non_trial_orders AS (

    SELECT *
    FROM orders_renamed
    -- Exclude GitLab.com trials from orders table to avoid duplicates with trials table
    -- Keep other trials (no gl_namespace_id) in orders table
    WHERE order_is_trial = FALSE
       OR (order_is_trial = TRUE AND gitlab_namespace_id IS NULL)

), historical_saas_trial_orders AS (

    SELECT *
    FROM orders_renamed
    -- Include historical GitLab.com trial orders (before 2025-08-12) from orders table
    WHERE order_is_trial = TRUE
      AND gitlab_namespace_id IS NOT NULL
      AND order_start_date < '2025-08-12'

)

-- UNION all sources: non-trial orders + historical GitLab.com trials + new GitLab.com trials
SELECT * FROM non_trial_orders
UNION ALL
SELECT * FROM historical_saas_trial_orders
UNION ALL
SELECT * FROM trials_renamed