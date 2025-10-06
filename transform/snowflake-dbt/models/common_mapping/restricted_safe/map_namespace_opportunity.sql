{{ simple_cte([
    ('dim_namespace', 'dim_namespace'),
    ('map_namespace_subscription_product', 'map_namespace_subscription_product'),
    ('dim_subscription', 'dim_subscription'),
    ('fct_crm_opportunity', 'fct_crm_opportunity'),
    ('dim_crm_opportunity', 'dim_crm_opportunity'),
    ('dim_crm_opportunity_flags', 'dim_crm_opportunity_flags'),
    ('dim_sales_qualified_source', 'dim_sales_qualified_source')
]) }}

-- Get the first paid subscription for each ultimate parent namespace
, first_namespace_subscription AS (
    
    SELECT
        map_namespace_subscription_product.dim_namespace_id,
        map_namespace_subscription_product.dim_subscription_id,
        map_namespace_subscription_product.date_actual AS first_subscription_date,
        map_namespace_subscription_product.dim_crm_account_id
    FROM map_namespace_subscription_product
    WHERE map_namespace_subscription_product.is_positive_mrr = TRUE
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY map_namespace_subscription_product.dim_namespace_id 
        ORDER BY map_namespace_subscription_product.date_actual ASC
    ) = 1

)

-- Map namespaces to opportunities through subscriptions
, namespace_to_opportunity AS (

    SELECT
        dim_namespace.ultimate_parent_namespace_id,
        dim_namespace.dim_namespace_id,
        first_namespace_subscription.dim_subscription_id,
        dim_subscription.dim_crm_opportunity_id,
        first_namespace_subscription.first_subscription_date,
        dim_subscription.subscription_name,
        dim_subscription.subscription_status,
        dim_subscription.is_questionable_opportunity_mapping,
        -- Add key opportunity attributes 
        dim_crm_opportunity.order_type,
        dim_crm_opportunity_flags.is_won,
        fct_crm_opportunity.close_date,
        dim_sales_qualified_source.sales_qualified_source_name,
        CASE 
            WHEN dim_crm_opportunity.order_type = '1. New - First Order'
                AND dim_crm_opportunity_flags.is_won = TRUE
            THEN TRUE
            ELSE FALSE
        END AS is_first_order_opportunity
        
    FROM dim_namespace
    -- Left join to preserve all namespaces, even those without subscriptions yet
    LEFT JOIN first_namespace_subscription
        ON dim_namespace.dim_namespace_id = first_namespace_subscription.dim_namespace_id
    LEFT JOIN dim_subscription
        ON first_namespace_subscription.dim_subscription_id = dim_subscription.dim_subscription_id
    LEFT JOIN fct_crm_opportunity
        ON dim_subscription.dim_crm_opportunity_id = fct_crm_opportunity.dim_crm_opportunity_id
    LEFT JOIN dim_crm_opportunity
        ON dim_subscription.dim_crm_opportunity_id = dim_crm_opportunity.dim_crm_opportunity_id
    LEFT JOIN dim_crm_opportunity_flags
        ON fct_crm_opportunity.dim_crm_opportunity_flags_sk = dim_crm_opportunity_flags.dim_crm_opportunity_flags_sk
    LEFT JOIN dim_sales_qualified_source
        ON fct_crm_opportunity.dim_sales_qualified_source_id = dim_sales_qualified_source.dim_sales_qualified_source_id
    -- Only include ultimate parent namespaces (top-level)
    WHERE dim_namespace.namespace_is_ultimate_parent = TRUE
        AND dim_namespace.is_deleted = FALSE
)

SELECT *
FROM namespace_to_opportunity