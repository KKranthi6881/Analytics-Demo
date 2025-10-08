{{ config(
    tags=["product", "mnpi_exception"],
    materialized = "table"
) }}

{{ simple_cte([
    ('dim_namespace', 'dim_namespace'),
    ('dim_installation', 'dim_installation'),
    ('map_namespace_subscription_product', 'map_namespace_subscription_product'),
    ('map_installation_subscription_product', 'map_installation_subscription_product'),
    ('dim_subscription', 'dim_subscription'),
    ('fct_crm_opportunity', 'fct_crm_opportunity'),
    ('dim_crm_opportunity', 'dim_crm_opportunity'),
    ('dim_crm_opportunity_source_and_path', 'dim_crm_opportunity_source_and_path'),
    ('dim_crm_opportunity_flags', 'dim_crm_opportunity_flags'),
    ('dim_sales_qualified_source', 'dim_sales_qualified_source')
]) }},

-- ============================================================================
-- GITLAB.COM NAMESPACES
-- ============================================================================

all_namespace_subscriptions AS (
  SELECT
    map_namespace_subscription_product.dim_namespace_id,
    map_namespace_subscription_product.dim_subscription_id,
    map_namespace_subscription_product.date_actual AS subscription_date,
    dim_subscription.dim_crm_opportunity_id,
    fct_crm_opportunity.new_logo_count,
    dim_crm_opportunity_flags.is_booked_net_arr,
    dim_crm_opportunity_source_and_path.subscription_type,
    dim_crm_opportunity.order_type,
    
    CASE 
      WHEN fct_crm_opportunity.new_logo_count != 0
        AND dim_crm_opportunity_flags.is_booked_net_arr = TRUE
      THEN 1
      WHEN dim_crm_opportunity_source_and_path.subscription_type = 'New Business'
      THEN 2
      ELSE 3
    END AS opportunity_priority
    
  FROM map_namespace_subscription_product
  INNER JOIN dim_subscription
    ON map_namespace_subscription_product.dim_subscription_id = dim_subscription.dim_subscription_id
  INNER JOIN fct_crm_opportunity
    ON dim_subscription.dim_crm_opportunity_id = fct_crm_opportunity.dim_crm_opportunity_id
  INNER JOIN dim_crm_opportunity
    ON fct_crm_opportunity.dim_crm_opportunity_id = dim_crm_opportunity.dim_crm_opportunity_id
  LEFT JOIN dim_crm_opportunity_flags
    ON fct_crm_opportunity.dim_crm_opportunity_flags_sk = dim_crm_opportunity_flags.dim_crm_opportunity_flags_sk
  LEFT JOIN dim_crm_opportunity_source_and_path
    ON fct_crm_opportunity.dim_crm_opportunity_source_and_path_sk = dim_crm_opportunity_source_and_path.dim_crm_opportunity_source_and_path_sk
  WHERE map_namespace_subscription_product.is_positive_mrr = TRUE
    AND dim_subscription.dim_crm_opportunity_id IS NOT NULL
  
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY map_namespace_subscription_product.dim_namespace_id
    ORDER BY 
      opportunity_priority,
      map_namespace_subscription_product.date_actual ASC,
      map_namespace_subscription_product.dim_subscription_id ASC
  ) = 1
),

namespace_to_opportunity AS (
  SELECT
    'GitLab.com' AS product_deployment_type,
    dim_namespace.ultimate_parent_namespace_id::VARCHAR AS product_entity_id,
    dim_namespace.dim_namespace_id,
    NULL AS dim_installation_id,
    
    all_namespace_subscriptions.dim_subscription_id,
    all_namespace_subscriptions.dim_crm_opportunity_id,
    all_namespace_subscriptions.subscription_date AS first_subscription_date,
    
    CASE 
      WHEN all_namespace_subscriptions.new_logo_count != 0
        AND all_namespace_subscriptions.is_booked_net_arr = TRUE
      THEN TRUE
      ELSE FALSE
    END AS is_first_order_opportunity,
    
    all_namespace_subscriptions.subscription_type,
    all_namespace_subscriptions.order_type,
    all_namespace_subscriptions.opportunity_priority
    
  FROM dim_namespace
  LEFT JOIN all_namespace_subscriptions
    ON dim_namespace.dim_namespace_id = all_namespace_subscriptions.dim_namespace_id
  WHERE dim_namespace.namespace_is_ultimate_parent = TRUE
    AND IFNULL(dim_namespace.is_deleted, FALSE) = FALSE
),

-- ============================================================================
-- SELF-MANAGED / DEDICATED INSTALLATIONS
-- ============================================================================

all_installation_subscriptions AS (
  SELECT
    map_installation_subscription_product.dim_installation_id,
    map_installation_subscription_product.dim_subscription_id,
    map_installation_subscription_product.date_actual AS subscription_date,
    dim_subscription.dim_crm_opportunity_id,
    fct_crm_opportunity.new_logo_count,
    dim_crm_opportunity_flags.is_booked_net_arr,
    dim_crm_opportunity_source_and_path.subscription_type,
    dim_crm_opportunity.order_type,
    
    CASE 
      WHEN fct_crm_opportunity.new_logo_count != 0
        AND dim_crm_opportunity_flags.is_booked_net_arr = TRUE
      THEN 1
      WHEN dim_crm_opportunity_source_and_path.subscription_type = 'New Business'
      THEN 2
      ELSE 3
    END AS opportunity_priority
    
  FROM map_installation_subscription_product
  INNER JOIN dim_subscription
    ON map_installation_subscription_product.dim_subscription_id = dim_subscription.dim_subscription_id
  INNER JOIN fct_crm_opportunity
    ON dim_subscription.dim_crm_opportunity_id = fct_crm_opportunity.dim_crm_opportunity_id
  INNER JOIN dim_crm_opportunity
    ON fct_crm_opportunity.dim_crm_opportunity_id = dim_crm_opportunity.dim_crm_opportunity_id
  LEFT JOIN dim_crm_opportunity_flags
    ON fct_crm_opportunity.dim_crm_opportunity_flags_sk = dim_crm_opportunity_flags.dim_crm_opportunity_flags_sk
  LEFT JOIN dim_crm_opportunity_source_and_path
    ON fct_crm_opportunity.dim_crm_opportunity_source_and_path_sk = dim_crm_opportunity_source_and_path.dim_crm_opportunity_source_and_path_sk
  WHERE map_installation_subscription_product.is_positive_mrr = TRUE
    AND dim_subscription.dim_crm_opportunity_id IS NOT NULL
  
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY map_installation_subscription_product.dim_installation_id
    ORDER BY 
      opportunity_priority,
      map_installation_subscription_product.date_actual ASC,
      map_installation_subscription_product.dim_subscription_id ASC
  ) = 1
),

installation_to_opportunity AS (
  SELECT
    COALESCE(dim_installation.product_deployment_type, 'Self-Managed') AS product_deployment_type,
    dim_installation.dim_installation_id::VARCHAR AS product_entity_id,
    NULL AS dim_namespace_id,
    dim_installation.dim_installation_id,
    
    all_installation_subscriptions.dim_subscription_id,
    all_installation_subscriptions.dim_crm_opportunity_id,
    all_installation_subscriptions.subscription_date AS first_subscription_date,
    
    CASE 
      WHEN all_installation_subscriptions.new_logo_count != 0
        AND all_installation_subscriptions.is_booked_net_arr = TRUE
      THEN TRUE
      ELSE FALSE
    END AS is_first_order_opportunity,
    
    all_installation_subscriptions.subscription_type,
    all_installation_subscriptions.order_type,
    all_installation_subscriptions.opportunity_priority
    
  FROM dim_installation
  LEFT JOIN all_installation_subscriptions
    ON dim_installation.dim_installation_id = all_installation_subscriptions.dim_installation_id
  WHERE dim_installation.product_deployment_type != 'Missing product_deployment_type'
    -- Optional: Filter out internal and staging installations
    -- AND dim_installation.is_internal = FALSE
    -- AND dim_installation.is_staging = FALSE
),

-- ============================================================================
-- UNION BOTH DEPLOYMENT TYPES
-- ============================================================================

unified_mapping AS (
  SELECT * FROM namespace_to_opportunity
  UNION ALL
  SELECT * FROM installation_to_opportunity
),

-- ============================================================================
-- ENRICH WITH FULL OPPORTUNITY DETAILS
-- ============================================================================

final AS (
  SELECT
    unified_mapping.product_entity_id,
    unified_mapping.product_deployment_type,
    unified_mapping.dim_namespace_id,
    unified_mapping.dim_installation_id,
    
    -- Subscription and opportunity IDs
    unified_mapping.dim_subscription_id,
    unified_mapping.dim_crm_opportunity_id,
    unified_mapping.first_subscription_date,
    
    -- Opportunity classification
    unified_mapping.is_first_order_opportunity,
    unified_mapping.subscription_type,
    unified_mapping.order_type,
    unified_mapping.opportunity_priority,
    
    -- Subscription details
    dim_subscription.subscription_name,
    dim_subscription.subscription_status,
    dim_subscription.is_questionable_opportunity_mapping,
    
    -- Opportunity details
    fct_crm_opportunity.close_date,
    dim_crm_opportunity_flags.is_booked_net_arr,
    dim_sales_qualified_source.sales_qualified_source_name
    
  FROM unified_mapping
  LEFT JOIN dim_subscription
    ON unified_mapping.dim_subscription_id = dim_subscription.dim_subscription_id
  LEFT JOIN fct_crm_opportunity
    ON unified_mapping.dim_crm_opportunity_id = fct_crm_opportunity.dim_crm_opportunity_id
  LEFT JOIN dim_crm_opportunity_flags
    ON fct_crm_opportunity.dim_crm_opportunity_flags_sk = dim_crm_opportunity_flags.dim_crm_opportunity_flags_sk
  LEFT JOIN dim_sales_qualified_source
    ON fct_crm_opportunity.dim_sales_qualified_source_id = dim_sales_qualified_source.dim_sales_qualified_source_id
)

SELECT *
FROM final
