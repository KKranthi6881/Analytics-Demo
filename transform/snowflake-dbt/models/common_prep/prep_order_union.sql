{{ simple_cte([
    ('orders','customers_db_orders_source'),
    ('trial', 'customers_db_trials_source'),
    ('trial_accounts', 'customers_db_trial_accounts_source'),
    ('customers','customers_db_customers_source'),
    ('orders_snapshots', 'customers_db_orders_snapshots_base')
]) }},

enriched AS (

  SELECT DISTINCT
    {{ generate_trial_order_id('trial.id') }}            AS order_id,                         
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
  -- Only include GitLab.com trials
  WHERE gitlab_namespace_id IS NOT NULL 
),

orders_lag AS (

  SELECT 
    order_id, 
    gitlab_namespace_id, 
    valid_from,
    order_is_trial,
    LAG(order_is_trial, 1, NULL) OVER (PARTITION BY order_id ORDER BY valid_from)  AS lag_order_trial
  FROM orders_snapshots
  
),

orders_edge_cases AS (

  -- customers can request extensions to subscriptions 
  -- In those cases, a trial is started
  -- The team didn't consider this edge case so currently these trials are being started in the orders data instead of the trials data
  -- MR tracking this work: https://gitlab.com/gitlab-com/support/toolbox/console-training-wheels/-/merge_requests/148
  SELECT order_id 
  FROM orders_lag
  WHERE order_is_trial = TRUE AND lag_order_trial = FALSE AND valid_from > '2025-08-12'

),

non_trial_orders AS (

  SELECT
    orders.order_id,
    orders.customer_id,
    orders.billing_account_id,
    orders.product_rate_plan_id,
    orders.subscription_id,
    orders.subscription_name,
    orders.subscription_name_slugify,
    orders.order_start_date,
    orders.order_end_date,
    orders.order_quantity,
    orders.order_created_at,
    orders.order_updated_at,
    orders.gitlab_namespace_id,
    orders.gitlab_namespace_name,
    orders.amendment_type,
    orders.order_is_trial,
    orders.last_extra_ci_minutes_sync_at,
    orders.zuora_account_id,
    orders.increased_billing_rate_notified_at,
    orders.order_source,
    orders.task_instance,
    NULL     AS trial_id,
    'orders' AS data_source
  FROM orders
-- Exclude GitLab.com trials from orders table to avoid duplicates with trials table
-- Keep other trials (no gl_namespace_id) in orders table  
WHERE order_is_trial = FALSE
    OR (order_is_trial = TRUE AND gitlab_namespace_id IS NULL)
    OR order_id IN (SELECT order_id FROM orders_edge_cases)

),


unioned AS (

  -- UNION all sources: non-trial orders + trials
  SELECT *
  FROM non_trial_orders

  UNION ALL

  SELECT *
  FROM enriched

)

SELECT *
FROM unioned
