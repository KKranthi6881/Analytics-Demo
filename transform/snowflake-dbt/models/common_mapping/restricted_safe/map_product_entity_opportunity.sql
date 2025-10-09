{{ config(
    tags=["product", "mnpi_exception"],
    materialized = "table"
) }}

{{ simple_cte([
    ('dim_namespace', 'dim_namespace'),
    ('dim_installation', 'dim_installation'),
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

namespace_subscriptions_with_opportunities AS (
  SELECT
    dim_subscription.namespace_id::NUMBER AS dim_namespace_id,
    dim_namespace.ultimate_parent_namespace_id,
    dim_subscription.dim_subscription_id,
    dim_subscription.subscription_start_date AS subscription_date,
    dim_subscription.dim_crm_opportunity_id,
    dim_subscription.subscription_status,
    
    -- Subscription fields for final output
    dim_subscription.subscription_name,
    dim_subscription.is_questionable_opportunity_mapping,
    
    -- Opportunity fields for final output
    fct_crm_opportunity.new_logo_count,
    fct_crm_opportunity.close_date,
    dim_crm_opportunity_flags.is_booked_net_arr,
    dim_crm_opportunity_source_and_path.subscription_type,
    dim_crm_opportunity.order_type,
    dim_sales_qualified_source.sales_qualified_source_name,
    
    -- Priority ranking for selecting the best subscription per namespace
    CASE 
      WHEN fct_crm_opportunity.new_logo_count != 0
        AND dim_crm_opportunity_flags.is_booked_net_arr = TRUE
      THEN 1  -- Priority 1: Strict First Order definition
      WHEN dim_crm_opportunity_source_and_path.subscription_type = 'New Business'
      THEN 2  -- Priority 2: New Business 
      ELSE 3  -- Priority 3: Everything else (Growth, Renewals, etc.)
    END AS opportunity_priority,
    
    -- Status ranking: prefer Active > Cancelled > Expired
    CASE dim_subscription.subscription_status
      WHEN 'Active' THEN 1
      WHEN 'Cancelled' THEN 2
      WHEN 'Expired' THEN 3
      ELSE 4
    END AS status_priority
    
  FROM dim_subscription
  INNER JOIN dim_namespace
    ON dim_subscription.namespace_id::NUMBER = dim_namespace.dim_namespace_id
  INNER JOIN fct_crm_opportunity
    ON dim_subscription.dim_crm_opportunity_id = fct_crm_opportunity.dim_crm_opportunity_id
  INNER JOIN dim_crm_opportunity
    ON fct_crm_opportunity.dim_crm_opportunity_id = dim_crm_opportunity.dim_crm_opportunity_id
  LEFT JOIN dim_crm_opportunity_flags
    ON fct_crm_opportunity.dim_crm_opportunity_flags_sk = dim_crm_opportunity_flags.dim_crm_opportunity_flags_sk
  LEFT JOIN dim_crm_opportunity_source_and_path
    ON fct_crm_opportunity.dim_crm_opportunity_source_and_path_sk = dim_crm_opportunity_source_and_path.dim_crm_opportunity_source_and_path_sk
  LEFT JOIN dim_sales_qualified_source
    ON fct_crm_opportunity.dim_sales_qualified_source_id = dim_sales_qualified_source.dim_sales_qualified_source_id
  WHERE dim_subscription.namespace_id IS NOT NULL
    AND dim_subscription.dim_crm_opportunity_id IS NOT NULL
    AND dim_subscription.subscription_status IN ('Active', 'Cancelled', 'Expired')
    AND dim_namespace.namespace_is_ultimate_parent = TRUE 
    AND IFNULL(dim_namespace.is_deleted, FALSE) = FALSE
    -- Exclude Professional Services and other non-product subscriptions
    AND dim_crm_opportunity.order_type NOT IN ('7. PS / Other', '4. Contraction', '5. Churn - Partial', '6. Churn - Final')
  
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY ultimate_parent_namespace_id
    ORDER BY 
      opportunity_priority ASC,
      status_priority ASC,
      subscription_date ASC,
      dim_subscription.dim_subscription_id ASC
    ) = 1
),

namespace_to_opportunity AS (
  SELECT
    'GitLab.com' AS product_deployment_type,
    ultimate_parent_namespace_id::VARCHAR AS product_entity_id,
    dim_namespace_id,
    NULL AS dim_installation_id,
    dim_subscription_id,
    dim_crm_opportunity_id,
    subscription_date AS first_subscription_date,
    subscription_type,
    order_type,
    opportunity_priority,
    subscription_name,
    subscription_status,
    is_questionable_opportunity_mapping,
    new_logo_count,
    close_date,
    is_booked_net_arr,
    sales_qualified_source_name
  FROM namespace_subscriptions_with_opportunities
),

-- ============================================================================
-- SELF-MANAGED / DEDICATED INSTALLATIONS
-- ============================================================================

installation_subscriptions_with_opportunities AS (
  SELECT
    map_installation_subscription_product.dim_installation_id,
    map_installation_subscription_product.dim_subscription_id,
    map_installation_subscription_product.date_actual AS subscription_date,
    dim_subscription.dim_crm_opportunity_id,
    
    -- Subscription fields for final output
    dim_subscription.subscription_name,
    dim_subscription.subscription_status,
    dim_subscription.is_questionable_opportunity_mapping,
    
    -- Opportunity fields for final output
    fct_crm_opportunity.new_logo_count,
    fct_crm_opportunity.close_date,
    dim_crm_opportunity_flags.is_booked_net_arr,
    dim_crm_opportunity_source_and_path.subscription_type,
    dim_crm_opportunity.order_type,
    dim_sales_qualified_source.sales_qualified_source_name,
    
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
  LEFT JOIN dim_sales_qualified_source
    ON fct_crm_opportunity.dim_sales_qualified_source_id = dim_sales_qualified_source.dim_sales_qualified_source_id
  WHERE map_installation_subscription_product.is_positive_mrr = TRUE
    AND dim_subscription.dim_crm_opportunity_id IS NOT NULL

  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY dim_installation_id
    ORDER BY 
      opportunity_priority ASC,
      subscription_date ASC,
      map_installation_subscription_product.dim_subscription_id ASC
  ) = 1
),

installation_to_opportunity AS (
  SELECT
    dim_installation.product_deployment_type AS product_deployment_type,
    dim_installation.dim_installation_id::VARCHAR AS product_entity_id,
    NULL AS dim_namespace_id,
    dim_installation.dim_installation_id,
    best_sub.dim_subscription_id,
    best_sub.dim_crm_opportunity_id,
    best_sub.subscription_date AS first_subscription_date,
    best_sub.subscription_type,
    best_sub.order_type,
    best_sub.opportunity_priority,
    best_sub.subscription_name,
    best_sub.subscription_status,
    best_sub.is_questionable_opportunity_mapping,
    best_sub.new_logo_count,
    best_sub.close_date,
    best_sub.is_booked_net_arr,
    best_sub.sales_qualified_source_name
  FROM dim_installation
  LEFT JOIN installation_subscriptions_with_opportunities AS best_sub
    ON dim_installation.dim_installation_id = best_sub.dim_installation_id
  WHERE dim_installation.product_deployment_type IN ('Self-Managed', 'Dedicated')
),

-- ============================================================================
-- COMBINE BOTH DEPLOYMENT TYPES
-- ============================================================================

unioned AS (
  SELECT
    product_deployment_type,
    product_entity_id,
    dim_namespace_id,
    dim_installation_id,
    dim_subscription_id,
    dim_crm_opportunity_id,
    first_subscription_date,
    subscription_type,
    order_type,
    opportunity_priority,
    subscription_name,
    subscription_status,
    is_questionable_opportunity_mapping,
    new_logo_count,
    close_date,
    is_booked_net_arr,
    sales_qualified_source_name
  FROM namespace_to_opportunity
  
  UNION ALL
  
  SELECT
    product_deployment_type,
    product_entity_id,
    dim_namespace_id,
    dim_installation_id,
    dim_subscription_id,
    dim_crm_opportunity_id,
    first_subscription_date,
    subscription_type,
    order_type,
    opportunity_priority,
    subscription_name,
    subscription_status,
    is_questionable_opportunity_mapping,
    new_logo_count,
    close_date,
    is_booked_net_arr,
    sales_qualified_source_name
  FROM installation_to_opportunity
),

final AS (
  SELECT 
    product_entity_id,
    product_deployment_type,
    dim_namespace_id,
    dim_installation_id,
    dim_subscription_id,
    dim_crm_opportunity_id,
    first_subscription_date,
    
    -- Calculate is_first_order_opportunity
    CASE 
      WHEN new_logo_count != 0 AND is_booked_net_arr = TRUE
      THEN TRUE
      ELSE FALSE
    END AS is_first_order_opportunity,
    
    subscription_type,
    order_type,
    opportunity_priority,
    subscription_name,
    subscription_status,
    is_questionable_opportunity_mapping,
    close_date,
    is_booked_net_arr,
    sales_qualified_source_name
  FROM unioned
)

SELECT *
FROM final