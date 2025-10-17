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
    ('dim_sales_qualified_source', 'dim_sales_qualified_source'),
    ('fct_charge', 'fct_charge'),
    ('dim_product_detail', 'dim_product_detail')
]) }},

-- ============================================================================
-- GITLAB.COM NAMESPACES 
-- ============================================================================

-- Identify subscriptions with licensed user base product charges (matches RPT filtering)
subscriptions_with_licensed_product AS (
  SELECT DISTINCT fct_charge.subscription_name
  FROM fct_charge
  INNER JOIN dim_product_detail
    ON fct_charge.dim_product_detail_id = dim_product_detail.dim_product_detail_id
  WHERE dim_product_detail.is_licensed_user_base_product = TRUE
    AND dim_product_detail.product_deployment_type = 'GitLab.com'
    AND fct_charge.mrr > 0
),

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
    fct_crm_opportunity.net_arr,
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
  -- Join to licensed product filter
  INNER JOIN subscriptions_with_licensed_product
    ON dim_subscription.subscription_name = subscriptions_with_licensed_product.subscription_name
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
  
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY ultimate_parent_namespace_id
    ORDER BY 
      opportunity_priority ASC,               -- Priority 1 (FO) > Priority 2 (New Business) > Priority 3
      fct_crm_opportunity.close_date ASC,     -- Earlier opportunity close date wins
      subscription_date ASC,                   -- If same close date, earlier subscription
      status_priority ASC,                    -- If same date, prefer Active
      dim_subscription.dim_subscription_id ASC -- Final tie breaker
  ) = 1
),

namespace_to_opportunity AS (
  SELECT
    'GitLab.com' AS product_deployment_type,
    dim_namespace.ultimate_parent_namespace_id::VARCHAR AS product_entity_id,
    dim_namespace.dim_namespace_id,
    NULL AS dim_installation_id,
    namespace_subscriptions_with_opportunities.dim_subscription_id,
    namespace_subscriptions_with_opportunities.dim_crm_opportunity_id,
    namespace_subscriptions_with_opportunities.subscription_date AS first_subscription_date,
    namespace_subscriptions_with_opportunities.subscription_type,
    namespace_subscriptions_with_opportunities.order_type,
    namespace_subscriptions_with_opportunities.opportunity_priority,
    namespace_subscriptions_with_opportunities.subscription_name,
    namespace_subscriptions_with_opportunities.subscription_status,
    namespace_subscriptions_with_opportunities.is_questionable_opportunity_mapping,
    namespace_subscriptions_with_opportunities.new_logo_count,
    namespace_subscriptions_with_opportunities.close_date,
    namespace_subscriptions_with_opportunities.net_arr,
    namespace_subscriptions_with_opportunities.is_booked_net_arr,
    namespace_subscriptions_with_opportunities.sales_qualified_source_name
  FROM dim_namespace
  LEFT JOIN namespace_subscriptions_with_opportunities
    ON dim_namespace.ultimate_parent_namespace_id = namespace_subscriptions_with_opportunities.ultimate_parent_namespace_id
  WHERE dim_namespace.namespace_is_ultimate_parent = TRUE
    AND IFNULL(dim_namespace.is_deleted, FALSE) = FALSE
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
    fct_crm_opportunity.net_arr,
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
  
    -- Status ranking: prefer Active > Cancelled > Expired
    CASE dim_subscription.subscription_status
      WHEN 'Active' THEN 1
      WHEN 'Cancelled' THEN 2
      WHEN 'Expired' THEN 3
      ELSE 4
    END AS status_priority
    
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
      opportunity_priority ASC,                                     -- Priority 1 (FO) > Priority 2 (New Business) > Priority 3
      fct_crm_opportunity.close_date ASC,                           -- Earlier opportunity close date wins
      subscription_date ASC,                                        -- If same close date, earlier subscription
      opportunity_priority ASC,                                     -- If same date, prefer Active
      map_installation_subscription_product.dim_subscription_id ASC -- Final tie breaker
  ) = 1
),

installation_to_opportunity AS (
  SELECT
    dim_installation.product_deployment_type AS product_deployment_type,
    dim_installation.dim_installation_id::VARCHAR AS product_entity_id,
    NULL AS dim_namespace_id,
    dim_installation.dim_installation_id,
    installation_subscriptions_with_opportunities.dim_subscription_id,
    installation_subscriptions_with_opportunities.dim_crm_opportunity_id,
    installation_subscriptions_with_opportunities.subscription_date AS first_subscription_date,
    installation_subscriptions_with_opportunities.subscription_type,
    installation_subscriptions_with_opportunities.order_type,
    installation_subscriptions_with_opportunities.opportunity_priority,
    installation_subscriptions_with_opportunities.subscription_name,
    installation_subscriptions_with_opportunities.subscription_status,
    installation_subscriptions_with_opportunities.is_questionable_opportunity_mapping,
    installation_subscriptions_with_opportunities.new_logo_count,
    installation_subscriptions_with_opportunities.close_date,
    installation_subscriptions_with_opportunities.net_arr,
    installation_subscriptions_with_opportunities.is_booked_net_arr,
    installation_subscriptions_with_opportunities.sales_qualified_source_name
  FROM dim_installation
  LEFT JOIN installation_subscriptions_with_opportunities
    ON dim_installation.dim_installation_id = installation_subscriptions_with_opportunities.dim_installation_id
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
    net_arr,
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
    net_arr,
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
    net_arr,
    is_booked_net_arr,
    sales_qualified_source_name
  FROM unioned
)

SELECT *
FROM final