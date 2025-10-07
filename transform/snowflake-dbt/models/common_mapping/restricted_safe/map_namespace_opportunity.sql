{{ simple_cte([
    ('dim_namespace', 'dim_namespace'),
    ('dim_installation', 'dim_installation'),
    ('map_namespace_subscription_product', 'map_namespace_subscription_product'),
    ('map_installation_subscription_product', 'map_installation_subscription_product'),
    ('dim_subscription', 'dim_subscription'),
    ('fct_crm_opportunity', 'fct_crm_opportunity'),
    ('dim_crm_opportunity', 'dim_crm_opportunity'),
    ('dim_sales_qualified_source', 'dim_sales_qualified_source'),
    ('dim_crm_opportunity_flags', 'dim_crm_opportunity_flags')
]) }},

-- ============================================================================
-- GITLAB.COM NAMESPACES
-- ============================================================================

-- Get all paid subscriptions for each namespace (ordered by date)
all_namespace_subscriptions AS (

  SELECT
    map_namespace_subscription_product.dim_namespace_id,
    map_namespace_subscription_product.dim_subscription_id,
    map_namespace_subscription_product.date_actual,
    ROW_NUMBER() OVER (
      PARTITION BY map_namespace_subscription_product.dim_namespace_id
      ORDER BY map_namespace_subscription_product.date_actual ASC
    ) AS subscription_order
  FROM map_namespace_subscription_product
  WHERE map_namespace_subscription_product.is_positive_mrr = TRUE

),

-- Get the first subscription that has an opportunity (not just the first subscription)
first_namespace_subscription AS (

  SELECT
    all_namespace_subscriptions.dim_namespace_id,
    all_namespace_subscriptions.dim_subscription_id,
    all_namespace_subscriptions.date_actual AS first_subscription_date,
    dim_subscription.dim_crm_opportunity_id
  FROM all_namespace_subscriptions
  INNER JOIN dim_subscription
    ON all_namespace_subscriptions.dim_subscription_id = dim_subscription.dim_subscription_id
  WHERE dim_subscription.dim_crm_opportunity_id IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY all_namespace_subscriptions.dim_namespace_id
    ORDER BY all_namespace_subscriptions.subscription_order ASC
  ) = 1

),

-- Map namespaces to opportunities through subscriptions
namespace_to_opportunity AS (

  SELECT
    'GitLab.com'                                        AS product_deployment_type,
    dim_namespace.ultimate_parent_namespace_id::VARCHAR AS product_entity_id,
    dim_namespace.dim_namespace_id,
    NULL                                                AS dim_installation_id,
    first_namespace_subscription.dim_subscription_id,
    first_namespace_subscription.dim_crm_opportunity_id,
    first_namespace_subscription.first_subscription_date
  FROM dim_namespace
  -- Left join to preserve all namespaces, even those without subscriptions yet
  LEFT JOIN first_namespace_subscription
    ON dim_namespace.dim_namespace_id = first_namespace_subscription.dim_namespace_id
    -- Only include ultimate parent namespaces (top-level)
  WHERE dim_namespace.namespace_is_ultimate_parent = TRUE
    AND IFNULL(dim_namespace.is_deleted, FALSE) = FALSE

),

-- ============================================================================
-- SELF-MANAGED INSTALLATIONS
-- ============================================================================

-- Get all paid subscriptions for each installation (ordered by date)
all_installation_subscriptions AS (

  SELECT
    map_installation_subscription_product.dim_installation_id,
    map_installation_subscription_product.dim_subscription_id,
    map_installation_subscription_product.date_actual,
    ROW_NUMBER() OVER (
      PARTITION BY map_installation_subscription_product.dim_installation_id
      ORDER BY map_installation_subscription_product.date_actual ASC
    ) AS subscription_order
  FROM map_installation_subscription_product
  WHERE map_installation_subscription_product.is_positive_mrr = TRUE

),

-- Get the first subscription that has an opportunity (not just the first subscription)
first_installation_subscription AS (

  SELECT
    all_installation_subscriptions.dim_installation_id,
    all_installation_subscriptions.dim_subscription_id,
    all_installation_subscriptions.date_actual AS first_subscription_date,
    dim_subscription.dim_crm_opportunity_id
  FROM all_installation_subscriptions
  INNER JOIN dim_subscription
    ON all_installation_subscriptions.dim_subscription_id = dim_subscription.dim_subscription_id
  WHERE dim_subscription.dim_crm_opportunity_id IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY all_installation_subscriptions.dim_installation_id
    ORDER BY all_installation_subscriptions.subscription_order ASC
  ) = 1

),

-- Map installations to opportunities through subscriptions
installation_to_opportunity AS (

  SELECT
    COALESCE(dim_installation.product_deployment_type, 'Self-Managed') AS product_deployment_type, -- currently including Dedicated. Should we only have Self-Managed?
    dim_installation.dim_installation_id::VARCHAR                      AS product_entity_id,
    NULL                                                               AS dim_namespace_id,
    dim_installation.dim_installation_id,
    first_installation_subscription.dim_subscription_id,
    first_installation_subscription.dim_crm_opportunity_id,
    first_installation_subscription.first_subscription_date
  FROM dim_installation
  -- Left join to preserve all installations, even those without subscriptions yet
  LEFT JOIN first_installation_subscription
    ON dim_installation.dim_installation_id = first_installation_subscription.dim_installation_id
  WHERE dim_installation.product_deployment_type != 'Missing product_deployment_type'
    -- Should we filter out internal and staging installations?
  --  AND dim_installation.is_internal = FALSE
  --  AND dim_installation.is_staging = FALSE

),

-- ============================================================================
-- UNION ALL DEPLOYMENT TYPES
-- ============================================================================

unified_mapping AS (

  SELECT * 
  FROM namespace_to_opportunity

  UNION ALL

  SELECT * 
  FROM installation_to_opportunity

),

final AS (

  SELECT
    unified_mapping.product_entity_id,
    unified_mapping.product_deployment_type,
    unified_mapping.dim_namespace_id,
    unified_mapping.dim_installation_id,
    unified_mapping.dim_subscription_id,
    unified_mapping.dim_crm_opportunity_id,
    unified_mapping.first_subscription_date,
    dim_subscription.subscription_name,
    dim_subscription.subscription_status,
    dim_subscription.is_questionable_opportunity_mapping,
    dim_crm_opportunity.order_type,
    dim_crm_opportunity_flags.is_booked_net_arr,
    fct_crm_opportunity.close_date,
    dim_sales_qualified_source.sales_qualified_source_name,
    CASE 
      WHEN dim_crm_opportunity.order_type IN ('1. New - First Order', '1. First Order')
        AND dim_crm_opportunity_flags.is_booked_net_arr = TRUE
      THEN TRUE
      ELSE FALSE
    END AS is_first_order_opportunity
  FROM unified_mapping
  LEFT JOIN dim_subscription
    ON unified_mapping.dim_subscription_id = dim_subscription.dim_subscription_id
  LEFT JOIN fct_crm_opportunity
    ON unified_mapping.dim_crm_opportunity_id = fct_crm_opportunity.dim_crm_opportunity_id
  LEFT JOIN dim_crm_opportunity
    ON unified_mapping.dim_crm_opportunity_id = dim_crm_opportunity.dim_crm_opportunity_id
  LEFT JOIN dim_crm_opportunity_flags
    ON fct_crm_opportunity.dim_crm_opportunity_flags_sk = dim_crm_opportunity_flags.dim_crm_opportunity_flags_sk
  LEFT JOIN dim_sales_qualified_source
    ON fct_crm_opportunity.dim_sales_qualified_source_id = dim_sales_qualified_source.dim_sales_qualified_source_id

)

SELECT *
FROM final
