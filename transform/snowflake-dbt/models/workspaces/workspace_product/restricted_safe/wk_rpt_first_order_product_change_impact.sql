{{ config({    
    "materialized":"table",
    "tags":["product", "mnpi_exception"]
}) }}

{{ simple_cte([
    ('mart_crm_opportunity', 'mart_crm_opportunity'),
    ('map_product_entity_first_order_opportunity', 'map_product_entity_first_order_opportunity'),
    ('rpt_plg_funnel', 'rpt_plg_funnel'),
    ('mart_behavior_structured_event', 'mart_behavior_structured_event'),
    ('dim_namespace', 'dim_namespace')
    ])
}},

/*
Step 1: Identify FO opportunities
*/

fo_opps AS (

  SELECT
    dim_crm_opportunity_id,
    close_date,
    close_fiscal_quarter_date,
    close_fiscal_quarter_name,
    sales_qualified_source_name,
    CASE
      WHEN sales_qualified_source_name IN ('Web Direct Generated') THEN 'Web Direct (X)' 
      ELSE 'Sales Assist (Y+Z)' 
    END AS growth_motion,
    CASE
      WHEN CONTAINS(LOWER(product_category), 'ultimate') THEN 'Ultimate'
      WHEN CONTAINS(LOWER(product_category), 'premium') THEN 'Premium'
      ELSE 'Unknown'
    END AS product_tier,
    new_logo_count
  FROM mart_crm_opportunity opp
  WHERE is_booked_net_arr = TRUE
    AND close_fiscal_year >= 2026 -->=FY26 product changes
    AND new_logo_count != 0

), 

/*
Step 2: Map those FO opps to product entities (where possible)
*/

fo_product_entities AS (

  SELECT
    fo_opps.dim_crm_opportunity_id,
    fo_opps.close_date,
    fo_opps.close_fiscal_quarter_date,
    fo_opps.close_fiscal_quarter_name,
    mapping.product_entity_id,
    mapping.product_deployment_type,
    IFF(rpt_plg_funnel.product_entity_id IS NOT NULL, TRUE, FALSE) AS is_mapped_to_growth_metrics,
    rpt_plg_funnel.product_entity_contains_valuable_signup,
    rpt_plg_funnel.has_team_activation
  FROM fo_opps
  INNER JOIN map_product_entity_first_order_opportunity mapping
    ON fo_opps.dim_crm_opportunity_id = mapping.dim_crm_opportunity_id
  LEFT JOIN rpt_plg_funnel
    ON mapping.product_entity_id = rpt_plg_funnel.product_entity_id

), 

/*
Step 3: Look for product entities that engaged with product changes
About 1 CTE per product change
*/

add_pricing_info_on_user_billing_page_prep AS (
  
  --engagement criteria defined in https://gitlab.com/gitlab-data/product-analytics/-/issues/3099
  SELECT DISTINCT
    'Add Pricing Info on User-Level Billing Page' AS change_name,
    flattened.value AS namespace_id,
    MIN(behavior_date) AS first_event_date
  FROM mart_behavior_structured_event events,
  LATERAL FLATTEN(input => PARSE_JSON(events.event_property)) flattened
  WHERE behavior_at >= '2025-10-07' -- new experience rolled out to 100% 
    AND event_category = 'profiles:billings:index' 
    AND event_action IN ('click_link_navigate_to_group', 'click_button_upgrade_to_premium', 
                         'click_link_compare_plans', 'click_dropdown_group_selection', 
                         'click_button_manage_billing')
  GROUP BY 1,2

), add_pricing_info_on_user_billing_page AS (

  SELECT
    prep.change_name,
    dim_namespace.ultimate_parent_namespace_id::VARCHAR AS product_entity_id,
    MIN(prep.first_event_date) AS first_event_date
  FROM add_pricing_info_on_user_billing_page_prep prep
  LEFT JOIN dim_namespace
    ON prep.namespace_id = dim_namespace.namespace_id
  GROUP BY 1,2

), route_help_compare_plans_to_group_billing_page AS (

  --engagement criteria defined in https://gitlab.com/gitlab-data/product-analytics/-/issues/3099
  SELECT
    'Route Help > Compare Plans to In-Product Group Billing Page' AS change_name,
    ultimate_parent_namespace_id::VARCHAR AS product_entity_id,
    MIN(behavior_date) AS first_event_date
  FROM mart_behavior_structured_event
  WHERE behavior_at >= '2025-06-27'
    AND event_action = 'click_link' 
    AND event_label = 'compare_gitlab_plans' 
  GROUP BY 1,2

), add_upgrade_cta_to_profile_menu_free_trial_users AS (

  --engagement criteria defined in https://gitlab.com/gitlab-data/product-analytics/-/issues/3099
  SELECT
    'Add Upgrade CTA to Profile Menu for Free and Trial Users' AS change_name,
    ultimate_parent_namespace_id::VARCHAR AS product_entity_id,
    MIN(behavior_date) AS first_event_date
  FROM mart_behavior_structured_event
  WHERE behavior_at >= '2025-10-29'
    AND event_action = 'click_link'
    AND event_label = 'upgrade_subscription'
    AND event_property = 'nav_user_menu'
  GROUP BY 1,2

), add_persistent_upgrade_prompt_to_free_dotcom_ux AS (

  --engagement criteria defined in https://gitlab.com/gitlab-data/product-analytics/-/issues/3099
  SELECT
    'Add Persistent Upgrade Prompt to Free GitLab.com UX' AS change_name,
    ultimate_parent_namespace_id::VARCHAR AS product_entity_id,
    MIN(behavior_date) AS first_event_date
  FROM mart_behavior_structured_event
  WHERE behavior_at >= '2025-11-05'
    AND event_action = 'click_trial_start_button'
    AND event_label = 'tier_badge_upgrade'
  GROUP BY 1,2

),

/*
Step 4: Join the product change data back to the FO product entities
*/

entities_with_product_changes AS (

  SELECT
    fo_product_entities.*,
    IFF(add_pricing_info_on_user_billing_page.product_entity_id IS NOT NULL, TRUE, FALSE) AS add_pricing_info_on_user_billing_page,
    IFF(route_help_compare_plans_to_group_billing_page.product_entity_id IS NOT NULL, TRUE, FALSE) AS route_help_compare_plans_to_group_billing_page,
    IFF(add_upgrade_cta_to_profile_menu_free_trial_users.product_entity_id IS NOT NULL, TRUE, FALSE) AS add_upgrade_cta_to_profile_menu_free_trial_users,
    IFF(add_persistent_upgrade_prompt_to_free_dotcom_ux.product_entity_id IS NOT NULL, TRUE, FALSE) AS add_persistent_upgrade_prompt_to_free_dotcom_ux
  FROM fo_product_entities
  LEFT JOIN add_pricing_info_on_user_billing_page
    ON fo_product_entities.product_entity_id = add_pricing_info_on_user_billing_page.product_entity_id
    AND fo_product_entities.close_date >= add_pricing_info_on_user_billing_page.first_event_date --close on/after product interaction date
  LEFT JOIN route_help_compare_plans_to_group_billing_page
    ON fo_product_entities.product_entity_id = route_help_compare_plans_to_group_billing_page.product_entity_id
    AND fo_product_entities.close_date >= route_help_compare_plans_to_group_billing_page.first_event_date --close on/after product interaction date
  LEFT JOIN add_upgrade_cta_to_profile_menu_free_trial_users
    ON fo_product_entities.product_entity_id = add_upgrade_cta_to_profile_menu_free_trial_users.product_entity_id
    AND fo_product_entities.close_date >= add_upgrade_cta_to_profile_menu_free_trial_users.first_event_date --close on/after product interaction date
  LEFT JOIN add_persistent_upgrade_prompt_to_free_dotcom_ux
    ON fo_product_entities.product_entity_id = add_persistent_upgrade_prompt_to_free_dotcom_ux.product_entity_id
    AND fo_product_entities.close_date >= add_persistent_upgrade_prompt_to_free_dotcom_ux.first_event_date --close on/after product interaction date

), 

/*
Step 5: Aggregate the product entity data back to the opportunity level
(A single opp can be associated with multiple product entities)
*/

opp_level AS (

  SELECT
    fo_opps.dim_crm_opportunity_id,
    fo_opps.close_date,
    fo_opps.close_fiscal_quarter_date,
    fo_opps.close_fiscal_quarter_name,
    fo_opps.growth_motion,
    fo_opps.product_tier,
    fo_opps.new_logo_count,
    IFNULL(MAX(IFF(entities.dim_crm_opportunity_id IS NOT NULL, TRUE, FALSE)), FALSE) AS is_mapped_to_product_entity,
    IFNULL(MAX(entities.product_deployment_type), 'Unknown') AS product_deployment_type,
    IFNULL(MAX(entities.is_mapped_to_growth_metrics), FALSE) AS is_mapped_to_growth_metrics,
    IFNULL(MAX(entities.product_entity_contains_valuable_signup)::VARCHAR, 'Unknown') AS product_entity_contains_valuable_signup,
    IFNULL(MAX(entities.has_team_activation)::VARCHAR, 'Unknown') AS has_team_activation,
    IFNULL(MAX(entities.add_pricing_info_on_user_billing_page)::VARCHAR, 'Unknown') AS add_pricing_info_on_user_billing_page,
    IFNULL(MAX(entities.route_help_compare_plans_to_group_billing_page)::VARCHAR, 'Unknown') AS route_help_compare_plans_to_group_billing_page,
    IFNULL(MAX(entities.add_upgrade_cta_to_profile_menu_free_trial_users)::VARCHAR, 'Unknown') AS add_upgrade_cta_to_profile_menu_free_trial_users,
    IFNULL(MAX(entities.add_persistent_upgrade_prompt_to_free_dotcom_ux)::VARCHAR, 'Unknown') AS add_persistent_upgrade_prompt_to_free_dotcom_ux
  FROM fo_opps
  LEFT JOIN entities_with_product_changes entities
    ON fo_opps.dim_crm_opportunity_id = entities.dim_crm_opportunity_id
  GROUP BY 1,2,3,4,5,6,7

)

SELECT *
FROM opp_level
