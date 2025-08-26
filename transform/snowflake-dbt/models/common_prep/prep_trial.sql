{{ config(
    tags=["mnpi_exception", "product"],
    snowflake_warehouse=generate_warehouse_name('XL')
) }}

{{ simple_cte([
    ('customers', 'customers_db_customers_source'),
    ('trial_accounts' , 'customers_db_trial_accounts_source'),
    ('namespaces', 'gitlab_dotcom_namespaces'),
    ('orders_snapshots', 'customers_db_orders_snapshots_base'),
    ('trials_snapshots', 'customers_db_trials_snapshots_source'),
    ('users', 'gitlab_dotcom_users')


]) }},

-- Historical trials from orders table (before 2025-08-12)
historical_dotcom_trial_orders AS (

    SELECT
      order_id::NUMBER             AS order_id,
      NULL                         AS trial_id,
      customer_id,
      gitlab_namespace_id::VARCHAR AS gitlab_namespace_id,
      product_rate_plan_id,
      subscription_id,
      subscription_name,
      subscription_name_slugify,
      order_start_date::DATE       AS order_start_date,
      order_end_date::DATE         AS order_end_date,
      order_created_at,
      order_updated_at,
      'orders'::VARCHAR            AS data_source,
      trial_type,
      trial_type_name,
      valid_from,
      valid_to
    FROM orders_snapshots
    -- Include historical GitLab.com trial orders (before 2025-08-12) from orders table
    WHERE order_is_trial = TRUE
      AND gitlab_namespace_id IS NOT NULL
      AND order_start_date < '2025-08-12'

-- New trials from trials table (2025-08-12 onwards)
), trials_snapshot_renamed AS (

    SELECT DISTINCT
      (trial.trial_id + 10000000)::NUMBER                   AS order_id,  -- Add 10000000 to distinguish from order_ids and avoid conflicts
      trial.trial_id                                        AS trial_id,  -- Field can be used to join to orders data
      customers.customer_id::NUMBER                         AS customer_id,
      trial.gitlab_namespace_id                             AS gitlab_namespace_id,
      trial.product_rate_plan_id                            AS product_rate_plan_id,
      NULL::VARCHAR                                         AS subscription_id, -- Not available in trials table
      trial.subscription_name                               AS subscription_name,
      {{zuora_slugify("trial.subscription_name")}}::VARCHAR AS subscription_name_slugify,
      trial.start_date                                      AS order_start_date,
      trial.end_date                                        AS order_end_date,
      trial.created_at                                      AS order_created_at,
      trial.updated_at                                      AS order_updated_at,
      'trials'::VARCHAR                                     AS data_source, -- Indicate this comes from trials table
      trial_type                                            AS trial_type,
      trial_type_name                                       AS trial_type_name,
      valid_from,
      valid_to
    FROM trials_snapshots AS trial
    -- Get customer_id for trials from customers table
    LEFT JOIN trial_accounts
      ON trial.trial_account_id = trial_accounts.id
    LEFT JOIN customers
      ON trial_accounts.email = customers.customer_email
      AND trial_accounts.company = customers.company
    -- Only include GitLab.com trials from 2025-08-12 onwards
    WHERE gitlab_namespace_id IS NOT NULL
      AND start_date >= '2025-08-12'

-- Combine all trials
), trials AS (

    SELECT *
    FROM historical_dotcom_trial_orders

    UNION ALL

    SELECT *
    FROM trials_snapshot_renamed

),

joined AS (

  SELECT DISTINCT

    trials.order_id                                         AS internal_order_id, --Specific to Customer Dot Orders and can only be joined to CDot Orders
    trials.trial_id                                         AS internal_trial_id, --Specific to Customer Dot Trials and can only be joined to CDot Trials
    trials.gitlab_namespace_id                              AS dim_namespace_id,
    trials.product_rate_plan_id,
    customers.customer_id                                   AS internal_customer_id, --Specific to Customer Dot Customers and can only be joined to CDot Customers
    users.user_id,
    IFF(users.user_id IS NOT NULL, TRUE, FALSE)             AS is_gitlab_user,
    users.created_at                                        AS user_created_at,
    namespaces.created_at                                   AS namespace_created_at,
    namespaces.namespace_type,
    trials.order_created_at,
    trials.order_updated_at,
    trials.trial_type,
    trials.trial_type_name,
    trials.order_start_date                                 AS trial_start_date,
    trials.order_end_date                                   AS trial_end_date,
    trials.data_source,
    customers.country,
    customers.company_size,
    valid_from,
    valid_to

  FROM trials
  LEFT JOIN customers
    ON trials.customer_id = customers.customer_id
  LEFT JOIN namespaces
    ON trials.gitlab_namespace_id = namespaces.namespace_id
  LEFT JOIN users
    ON customers.customer_provider_user_id::VARCHAR = users.user_id::VARCHAR
  WHERE trial_start_date IS NOT NULL

),

final AS (

  SELECT
    --Primary Key--
    {{ dbt_utils.generate_surrogate_key(['joined.internal_order_id', 'joined.dim_namespace_id', 'joined.order_updated_at']) }} AS trial_pk,

    --Natural Key--
    joined.internal_order_id,

    --Foreign Keys--
    joined.internal_trial_id,
    joined.dim_namespace_id,
    joined.product_rate_plan_id,
    joined.internal_customer_id,
    joined.user_id,

    --Other Attributes
    joined.is_gitlab_user,
    joined.user_created_at,

    joined.namespace_created_at,
    joined.namespace_type,

    joined.country,
    joined.company_size,

    joined.data_source,
    joined.order_created_at,
    joined.order_updated_at,
    joined.trial_type,
    joined.trial_type_name,
    joined.trial_start_date,
    joined.trial_end_date,
    joined.valid_from,
    joined.valid_to

  FROM joined

)

{{ dbt_audit(
    cte_ref="final",
    created_by="@michellecooper",
    updated_by="@utkarsh060",
    created_date="2024-10-23",
    updated_date="2025-08-23"
) }}
