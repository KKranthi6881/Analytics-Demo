{{ config(
    tags=["product", "mnpi_exception"]
) }}


{{ simple_cte([
    ('prep_namespace', 'prep_namespace'),
    ('prep_ping_instance', 'prep_ping_instance'),
    ('prep_latest_seat_link_installation', 'prep_latest_seat_link_installation'),
    ('map_installation_subscription_product', 'map_installation_subscription_product'),
    ('prep_subscription', 'prep_subscription'),
    ('prep_subscription_opportunity_mapping', 'prep_subscription_opportunity_mapping'), 
    ('prep_crm_opportunity', 'prep_crm_opportunity'),
    ('prep_charge', 'prep_charge'),
    ('prep_product_detail', 'dim_product_detail')
]) }},

-- ============================================================================
-- GITLAB.COM NAMESPACES 
-- ============================================================================

-- Identify subscriptions with licensed user base product charges (matches RPT filtering)
subscriptions_with_licensed_product AS (
  SELECT DISTINCT prep_charge.subscription_name
  FROM prep_charge
  INNER JOIN prep_product_detail
    ON prep_charge.dim_product_detail_id = prep_product_detail.dim_product_detail_id
  WHERE prep_product_detail.is_licensed_user_base_product = TRUE
    AND prep_product_detail.product_deployment_type = 'GitLab.com'
    AND prep_charge.mrr > 0
),

namespace_subscriptions_with_opportunities AS (
  SELECT
    prep_subscription.namespace_id            AS dim_namespace_id,
    prep_namespace.ultimate_parent_namespace_id,
    prep_subscription.dim_subscription_id,
    prep_subscription.subscription_start_date AS subscription_date,
    -- Use COALESCE to get opportunity ID from mapping table if not in prep_subscription
    COALESCE(
      prep_subscription.dim_crm_opportunity_id,
      prep_subscription_opportunity_mapping.dim_crm_opportunity_id
    ) AS dim_crm_opportunity_id,
    prep_subscription.subscription_status,

    -- Subscription fields for final output
    prep_subscription.subscription_name,
    COALESCE(
      prep_subscription_opportunity_mapping.is_questionable_opportunity_mapping,
      0
    ) AS is_questionable_opportunity_mapping,

    -- Opportunity fields for final output
    prep_crm_opportunity.new_logo_count,
    prep_crm_opportunity.close_date,
    prep_crm_opportunity.net_arr,
    prep_crm_opportunity.is_booked_net_arr,
    prep_crm_opportunity.subscription_type,
    prep_crm_opportunity.order_type,
    prep_crm_opportunity.sales_qualified_source,

    -- Priority ranking for selecting the best subscription per namespace
    CASE
      WHEN prep_crm_opportunity.new_logo_count != 0
        AND prep_crm_opportunity.is_booked_net_arr = TRUE
        THEN 1  -- Priority 1: Strict First Order definition
      WHEN prep_crm_opportunity.subscription_type = 'New Business'
        THEN 2  -- Priority 2: New Business 
      ELSE 3  -- Priority 3: Everything else (Growth, Renewals, etc.)
    END                                      AS opportunity_priority,

    -- Status ranking: prefer Active > Cancelled > Expired
    CASE prep_subscription.subscription_status
      WHEN 'Active' THEN 1
      WHEN 'Cancelled' THEN 2
      WHEN 'Expired' THEN 3
      ELSE 4
    END                                      AS status_priority

  FROM prep_subscription
  INNER JOIN prep_namespace
    ON prep_subscription.namespace_id::NUMBER = prep_namespace.namespace_id
    AND prep_namespace.is_currently_valid = TRUE
  LEFT JOIN prep_subscription_opportunity_mapping
    ON prep_subscription.dim_subscription_id = prep_subscription_opportunity_mapping.dim_subscription_id
  INNER JOIN prep_crm_opportunity
    ON COALESCE(
      prep_subscription.dim_crm_opportunity_id,
      prep_subscription_opportunity_mapping.dim_crm_opportunity_id
    ) = prep_crm_opportunity.dim_crm_opportunity_id
  INNER JOIN subscriptions_with_licensed_product
    ON prep_subscription.subscription_name = subscriptions_with_licensed_product.subscription_name
  WHERE prep_subscription.namespace_id IS NOT NULL
    AND COALESCE(
      prep_subscription.dim_crm_opportunity_id,
      prep_subscription_opportunity_mapping.dim_crm_opportunity_id
    ) IS NOT NULL
    AND prep_subscription.subscription_status IN ('Active', 'Cancelled', 'Expired')
    AND prep_namespace.namespace_is_ultimate_parent = TRUE
    AND COALESCE(prep_namespace.is_deleted, FALSE) = FALSE
    AND prep_crm_opportunity.is_live = TRUE
    AND prep_crm_opportunity.is_deleted = FALSE

  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY ultimate_parent_namespace_id
    ORDER BY
      opportunity_priority ASC,                       
      prep_crm_opportunity.close_date ASC,            
      subscription_date ASC,                          
      status_priority ASC,                            
      prep_subscription.dim_subscription_id ASC       
  ) = 1
),

namespace_to_opportunity AS (
  SELECT
    'GitLab.com'                                                 AS product_deployment_type,
    prep_namespace.ultimate_parent_namespace_id::VARCHAR         AS product_entity_id,
    prep_namespace.namespace_id                                  AS dim_namespace_id,
    NULL                                                         AS dim_installation_id,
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
    namespace_subscriptions_with_opportunities.sales_qualified_source
  FROM prep_namespace
  LEFT JOIN namespace_subscriptions_with_opportunities
    ON prep_namespace.ultimate_parent_namespace_id = namespace_subscriptions_with_opportunities.ultimate_parent_namespace_id
  WHERE prep_namespace.namespace_is_ultimate_parent = TRUE
    AND prep_namespace.is_currently_valid = TRUE
    AND COALESCE(prep_namespace.is_deleted, FALSE) = FALSE
),

-- ============================================================================
-- SELF-MANAGED / DEDICATED INSTALLATIONS
-- ============================================================================

-- This mimics the key fields from dim_installation needed for this mapping
ping_installations AS (
  -- Get most recent deployment type from service ping
  SELECT
    dim_installation_id,
    ping_deployment_type AS product_deployment_type
  FROM prep_ping_instance
  WHERE dim_installation_id IS NOT NULL
  QUALIFY ROW_NUMBER() OVER(PARTITION BY dim_installation_id ORDER BY ping_created_at DESC) = 1
),

seat_link_only_installations AS (
  SELECT DISTINCT
    prep_latest_seat_link_installation.dim_installation_id,
    IFF(
      prep_latest_seat_link_installation.product_deployment_type = '(Unknown Deployment Type)',
      NULL,
      prep_latest_seat_link_installation.product_deployment_type
    ) AS product_deployment_type
  FROM prep_latest_seat_link_installation 
  LEFT JOIN ping_installations 
    ON prep_latest_seat_link_installation.dim_installation_id = ping_installations.dim_installation_id
  WHERE prep_latest_seat_link_installation.dim_installation_id IS NOT NULL
    AND prep_latest_seat_link_installation.dim_instance_id IS NOT NULL
    AND ping_installations.dim_installation_id IS NULL  -- Only include if NOT in ping_installations
),

installations AS (
  -- Combine both installation sources
  SELECT 
    dim_installation_id,
    product_deployment_type
  FROM ping_installations

  UNION ALL

  SELECT 
    dim_installation_id,
    product_deployment_type
  FROM seat_link_only_installations
),

installation_subscriptions_with_opportunities AS (
  SELECT
    map_installation_subscription_product.dim_installation_id,
    map_installation_subscription_product.dim_subscription_id,
    map_installation_subscription_product.date_actual AS subscription_date,
    -- Use COALESCE to get opportunity ID from mapping table if not in prep_subscription
    COALESCE(
      prep_subscription.dim_crm_opportunity_id,
      prep_subscription_opportunity_mapping.dim_crm_opportunity_id
    ) AS dim_crm_opportunity_id,

    -- Subscription fields for final output
    prep_subscription.subscription_name,
    prep_subscription.subscription_status,
    COALESCE(
      prep_subscription_opportunity_mapping.is_questionable_opportunity_mapping,
      0
    ) AS is_questionable_opportunity_mapping,

    -- Opportunity fields for final output
    prep_crm_opportunity.new_logo_count,
    prep_crm_opportunity.close_date,
    prep_crm_opportunity.net_arr,
    prep_crm_opportunity.is_booked_net_arr,
    prep_crm_opportunity.subscription_type,
    prep_crm_opportunity.order_type,
    prep_crm_opportunity.sales_qualified_source,

    CASE
      WHEN prep_crm_opportunity.new_logo_count != 0
        AND prep_crm_opportunity.is_booked_net_arr = TRUE
        THEN 1
      WHEN prep_crm_opportunity.subscription_type = 'New Business'
        THEN 2
      ELSE 3
    END                                               AS opportunity_priority,

    -- Status ranking: prefer Active > Cancelled > Expired
    CASE prep_subscription.subscription_status
      WHEN 'Active' THEN 1
      WHEN 'Cancelled' THEN 2
      WHEN 'Expired' THEN 3
      ELSE 4
    END                                               AS status_priority

  FROM map_installation_subscription_product
  INNER JOIN prep_subscription
    ON map_installation_subscription_product.dim_subscription_id = prep_subscription.dim_subscription_id
  LEFT JOIN prep_subscription_opportunity_mapping
    ON prep_subscription.dim_subscription_id = prep_subscription_opportunity_mapping.dim_subscription_id
  INNER JOIN prep_crm_opportunity
    ON COALESCE(
      prep_subscription.dim_crm_opportunity_id,
      prep_subscription_opportunity_mapping.dim_crm_opportunity_id
    ) = prep_crm_opportunity.dim_crm_opportunity_id
  WHERE map_installation_subscription_product.is_positive_mrr = TRUE
    AND COALESCE(
      prep_subscription.dim_crm_opportunity_id,
      prep_subscription_opportunity_mapping.dim_crm_opportunity_id
    ) IS NOT NULL
    AND prep_crm_opportunity.is_live = TRUE
    AND prep_crm_opportunity.is_deleted = FALSE

  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY dim_installation_id
    ORDER BY
      opportunity_priority ASC,                                     
      prep_crm_opportunity.close_date ASC,                          
      subscription_date ASC,                                        
      status_priority ASC,                                          
      map_installation_subscription_product.dim_subscription_id ASC 
  ) = 1
),

installation_to_opportunity AS (
  SELECT
    installations.product_deployment_type,
    installations.dim_installation_id::VARCHAR                   AS product_entity_id,
    NULL                                                         AS dim_namespace_id,
    installations.dim_installation_id,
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
    installation_subscriptions_with_opportunities.sales_qualified_source
  FROM installations
  LEFT JOIN installation_subscriptions_with_opportunities
    ON installations.dim_installation_id = installation_subscriptions_with_opportunities.dim_installation_id
  WHERE installations.product_deployment_type IN ('Self-Managed', 'Dedicated')
),

-- ============================================================================
-- COMBINE BOTH DEPLOYMENT TYPES
-- ============================================================================


final AS (
  SELECT
    product_deployment_type,
    product_entity_id,
    dim_namespace_id,
    dim_installation_id,
    dim_subscription_id,
    dim_crm_opportunity_id,
    first_subscription_date,
    subscription_type,
    subscription_name,
    subscription_status,
    is_questionable_opportunity_mapping  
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
    subscription_name,
    subscription_status,
    is_questionable_opportunity_mapping  
  FROM installation_to_opportunity
)

SELECT *
FROM final