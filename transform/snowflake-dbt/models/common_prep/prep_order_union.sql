{{ simple_cte([
    ('orders','customers_db_orders_source'),
    ('trial', 'customers_db_trials_source'),
    ('trial_accounts', 'customers_db_trial_accounts_source'),
    ('customers','customers_db_customers_source')
]) }}

, enriched AS (

  SELECT DISTINCT
    (trial.id + 10000000)::NUMBER                        AS order_id,                                     
    customers.customer_id                                AS customer_id,
    trial_accounts.billing_account_id                    AS billing_account_id,
    trial.product_rate_plan_id                           AS product_rate_plan_id,
    NULL                                                 AS subscription_id, 
    trial.subscription_name                              AS subscription_name,
    {{zuora_slugify("trial.subscription_name")}}         AS subscription_name_slugify,
    trial.start_date                                     AS order_start_date,
    trial.end_date                                       AS order_end_date,
    trial.quantity                                       AS order_quantity,
    trial.created_at                                     AS order_created_at,
    trial.updated_at                                     AS order_updated_at,
    trial.gitlab_namespace_id                            AS gitlab_namespace_id,
    trial.gitlab_namespace_name                          AS gitlab_namespace_name,
    NULL                                                 AS amendment_type,
    TRUE                                                 AS order_is_trial, 
    NULL                                                 AS last_extra_ci_minutes_sync_at, 
    NULL                                                 AS zuora_account_id, 
    NULL                                                 AS increased_billing_rate_notified_at,
    NULL                                                 AS source,
    NULL                                                 AS task_instance,
    trial.id                                             AS trial_id,  -- Field can be used to join to orders data
    'trials'                                             AS data_source
  FROM trial
  LEFT JOIN trial_accounts
    ON trial.trial_account_id = trial_accounts.id
  LEFT JOIN customers
    ON trial_accounts.email = customers.customer_email   
      AND trial_accounts.company = customers.company
),

 non_trial_orders AS (

    SELECT 
      orders.*,
      NULL AS trial_id,
      'orders' AS data_source 
    FROM orders
    -- Exclude GitLab.com trials from orders table to avoid duplicates with trials table
    -- Keep other trials (no gl_namespace_id) in orders table
    WHERE order_is_trial = FALSE

), unioned AS (

  -- UNION all sources: non-trial orders + trials
  SELECT * 
  FROM non_trial_orders

  UNION ALL

  SELECT * 
  FROM enriched

)

SELECT *
FROM unioned