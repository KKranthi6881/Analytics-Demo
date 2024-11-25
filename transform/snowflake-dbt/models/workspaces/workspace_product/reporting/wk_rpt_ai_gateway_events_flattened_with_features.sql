{{ config(
    materialized='table',
    tags=["mnpi_exception", "product"]
) }}

{{ simple_cte([
    ('wk_mart_behavior_structured_event_ai_gateway_flattened','wk_mart_behavior_structured_event_ai_gateway_flattened'),
    ('wk_cloud_connector_configuration', 'wk_cloud_connector_configuration')
    ])
}},

base AS (

    SELECT 
        e.*
        EXCLUDE(created_by, updated_by, model_created_date, model_updated_date, dbt_created_at, dbt_updated_at),
        behavior_at::DATE AS behavior_date,
        CASE
            WHEN enabled_by_product_deployment_type = 'GitLab.com' THEN enabled_by_ultimate_parent_namespace_id::VARCHAR
            WHEN dim_installation_id IS NOT NULL THEN dim_installation_id
        END AS enabled_by_product_entity_id,
        CASE
            WHEN enabled_by_product_deployment_type = 'GitLab.com' THEN 'ultimate_parent_namespace_id'
            WHEN dim_installation_id IS NOT NULL THEN 'dim_installation_id'
        END AS enabled_by_product_entity_type,
        CASE
            WHEN enabled_by_product_deployment_type = 'GitLab.com' THEN enabled_by_internal_namespace
            WHEN dim_installation_id IS NOT NULL THEN enabled_by_internal_installation
            ELSE FALSE
        END AS enabled_by_internal_product_entity,
        CASE 
            WHEN enabled_by_product_tier_names_at_event_time IS NULL THEN 'No Product Tier Subscription' 
            ELSE ARRAY_TO_STRING(enabled_by_product_tier_names_at_event_time, ', ')
        END AS enabled_by_product_tier,
        CASE
            WHEN enabled_by_add_on_product_at_event_time LIKE '%Duo Pro%' THEN 'Duo Pro Subscription'
            WHEN enabled_by_add_on_product_at_event_time LIKE '%Duo Enterprise%' THEN 'Duo Enterprise Subscription'
            ELSE NULL
        END AS duo_subscriptions_clean, -- to be used in enabled_by_duo_add_on
        CASE 
            WHEN duo_subscriptions_clean IS NOT NULL AND enabled_by_add_on_trial_product_at_event_time IS NOT NULL THEN duo_subscriptions_clean || ', ' || enabled_by_add_on_trial_product_at_event_time
            WHEN duo_subscriptions_clean IS NOT NULL THEN duo_subscriptions_clean
            WHEN enabled_by_add_on_trial_product_at_event_time IS NOT NULL THEN enabled_by_add_on_trial_product_at_event_time
            ELSE 'None'
        END AS enabled_by_duo_add_on_detail,
            CASE 
            WHEN duo_subscriptions_clean IS NOT NULL THEN 'Duo Subscription'
            WHEN enabled_by_add_on_trial_product_at_event_time IS NOT NULL THEN 'Duo Trial'
            ELSE 'None'
        END AS enabled_by_duo_add_on, -- simplified into sub, trial, and none categories
        c.feature_name
            AS feature
    FROM wk_mart_behavior_structured_event_ai_gateway_flattened e
    LEFT JOIN wk_cloud_connector_configuration c
        ON e.behavior_at::DATE BETWEEN IFF(COALESCE(c.valid_from, '2024-08-03') < '2024-08-09', '2024-08-03', c.valid_from)::DATE AND COALESCE(c.valid_to, CURRENT_DATE)::DATE -- before 2024-08-08 the historical snapshot was not consistently established. For complete mapping logic this date logic is needed. 
        AND c.unit_primitive_name = e.unit_primitive
        AND c.environment_name = 'production'

)

	{{ dbt_audit(
    cte_ref="base",
    created_by="@eneuberger",
    updated_by="@eneuberger",
    created_date="2024-11-18",
    updated_date="2024-11-21"
) }}