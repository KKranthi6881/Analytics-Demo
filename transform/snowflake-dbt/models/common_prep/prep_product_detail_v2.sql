{{ config(
    tags=["mnpi_exception"]
) }}

WITH zuora_product AS (
    SELECT *
    FROM {{ ref('zuora_product_source') }}
),

zuora_product_rate_plan AS (
    SELECT *
    FROM {{ ref('zuora_product_rate_plan_source') }}
),

zuora_product_rate_plan_charge AS (
    SELECT *
    FROM {{ ref('zuora_product_rate_plan_charge_source') }}
),

sfdc_zuora_product AS (
    SELECT *
    FROM {{ ref('sfdc_zqu_zproduct_source') }}
),

sfdc_zuora_product_rate_plan AS (
    SELECT *
    FROM {{ ref('sfdc_zqu_product_rate_plan_source') }}
),

zuora_product_rate_plan_charge_tier AS (
    SELECT *
    FROM {{ ref('zuora_product_rate_plan_charge_tier_source') }}
),

-- Inline tier determination logic (previously in map_product_tier)
tier_classification AS (
    SELECT
        zuora_product_rate_plan.product_rate_plan_id,
        zuora_product_rate_plan.product_rate_plan_name,
        
        -- Product Tier Historical Logic
        CASE
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE '%saas - ultimate%'
                THEN 'SaaS - Ultimate'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE '%saas - premium%'
                THEN 'SaaS - Premium'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE ANY ('%dedicated - ultimate%', 'dedicated - gitlab duo with amazon q%')
                THEN 'Dedicated - Ultimate'        
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE ANY ('%ultimate%', 'self-managed - gitlab duo with amazon q%')
                THEN 'Self-Managed - Ultimate'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE '%premium%'
                THEN 'Self-Managed - Premium'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE 'gold%'
                THEN 'SaaS - Gold'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE 'silver%'
                THEN 'SaaS - Silver'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE '%bronze%'
                THEN 'SaaS - Bronze'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE '%starter%'
                THEN 'Self-Managed - Starter'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE 'gitlab enterprise edition%'
                THEN 'Self-Managed - Starter'
            WHEN zuora_product_rate_plan.product_rate_plan_name = 'Pivotal Cloud Foundry Tile for GitLab EE'
                THEN 'Self-Managed - Starter'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE 'plus%'
                THEN 'Plus'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE 'standard%'
                THEN 'Standard'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE 'basic%'
                THEN 'Basic'
            WHEN zuora_product_rate_plan.product_rate_plan_name = 'Trueup'
                THEN 'Trueup'
            WHEN LTRIM(LOWER(zuora_product_rate_plan.product_rate_plan_name)) LIKE 'githost%'
                THEN 'GitHost'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE ANY ('%quick start with ha%', '%proserv training per-seat add-on%', 'dedicated engineer%')
                THEN 'Support'
            WHEN TRIM(zuora_product_rate_plan.product_rate_plan_name) IN (
                'GitLab Service Package', 'Implementation Services Quick Start', 'Implementation Support',
                'Support Package', 'Admin Training', 'CI/CD Training', 'GitLab Project Management Training',
                'GitLab with Git Basics Training', 'Travel Expenses', 'Training Workshop',
                'GitLab for Project Managers Training - Remote', 'GitLab with Git Basics Training - Remote',
                'GitLab for System Administrators Training - Remote', 'GitLab CI/CD Training - Remote',
                'InnerSourcing Training - Remote for your team', 'GitLab DevOps Fundamentals Training',
                'Self-Managed Rapid Results Consulting', 'Gitlab.com Rapid Results Consulting',
                'GitLab Security Essentials Training - Remote Delivery', 'InnerSourcing Training - At your site',
                'Migration+', 'One Time Discount', 'LDAP Integration', 'Dedicated Implementation Services',
                'Quick Start without HA, less than 500 users', 'Jenkins Integration', 'Hourly Consulting',
                'JIRA Integration', 'Custom PS Education Services', 'GitLab CI/CD Training - Onsite',
                'GitLab DevSecOps Fundamentals Training - Remote', 'GitLab Agile Portfolio Management Training - Remote',
                'GitLab System Administration Training - Onsite', 'GitLab Agile Portfolio Management Training - Onsite',
                'GitLab Security Essentials Training - Remote', 'GitLab with Git Fundamentals Training - Onsite',
                'GitLab with Git Fundamentals Training - Remote', 'Implementation QuickStart - GitLab.com',
                'GitLab Security Essentials Training - Onsite', 'Implementation QuickStart - Self Managed (HA)'
            )
                THEN 'Support'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE 'gitlab geo%'
                THEN 'SaaS - Other'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE 'ci runner%'
                THEN 'SaaS - Other'
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE 'discount%'
                THEN 'Other'
            WHEN TRIM(zuora_product_rate_plan.product_rate_plan_name) IN ('#movingtogitlab', 'Payment Gateway Test', 'EdCast Settlement Revenue')
                THEN 'Other'
            WHEN TRIM(zuora_product_rate_plan.product_rate_plan_name) IN ('File Locking', 'Time Tracking', '1,000 CI Minutes', '1,000 Compute Minutes')
                THEN 'SaaS - Other'
            WHEN TRIM(zuora_product_rate_plan.product_rate_plan_name) IN ('Gitlab Storage 10GB')
                THEN 'Storage'
            ELSE 'Not Applicable'
        END AS product_tier_historical,
        
        zuora_product.product_delivery_type AS product_delivery_type_active,
        zuora_product.product_deployment_type AS product_deployment_type_active,
        zuora_product.product_tier AS product_tier_active,
        zuora_product.category AS product_category,
        zuora_product_rate_plan.effective_start_date,
        zuora_product_rate_plan.effective_end_date
        
    FROM zuora_product_rate_plan
    INNER JOIN zuora_product
        ON zuora_product.product_id = zuora_product_rate_plan.product_id
    WHERE zuora_product_rate_plan.is_deleted = FALSE
),

tier_mapping AS (
    SELECT
        product_rate_plan_id,
        product_rate_plan_name,
        product_tier_historical,
        
        -- Product Tier Legacy (Gold->Ultimate, Silver->Premium mapping)
        CASE
            WHEN product_tier_historical = 'SaaS - Gold'
                THEN 'SaaS - Ultimate'
            WHEN product_tier_historical = 'SaaS - Silver'
                THEN 'SaaS - Premium'
            ELSE product_tier_historical
        END AS product_tier_legacy,
        
        -- Product Delivery Type Legacy
        CASE
            WHEN LOWER(product_tier_historical) LIKE '%self-managed%'
                THEN 'Self-Managed'
            WHEN LOWER(product_tier_historical) LIKE ANY ('%saas%', 'storage', 'standard', 'basic', 'plus', 'githost', 'dedicated - ultimate%')
                THEN 'SaaS'
            WHEN product_tier_historical = 'SaaS - Other'
                THEN 'SaaS'
            WHEN product_tier_historical IN ('Other', 'Support', 'Trueup')
                THEN 'Others'
            WHEN product_tier_historical = 'Not Applicable'
                THEN 'Not Applicable'
            ELSE NULL
        END AS product_delivery_type_legacy,
        
        -- Product Deployment Type Legacy
        CASE
            WHEN LOWER(product_tier_historical) LIKE '%self-managed%'
                THEN 'Self-Managed'
            WHEN LOWER(product_tier_historical) LIKE 'dedicated - ultimate%'
                THEN 'Dedicated'
            WHEN LOWER(product_tier_historical) LIKE ANY ('%saas%', 'storage', 'standard', 'basic', 'plus', 'githost', 'saas - other')
                THEN 'GitLab.com'
            WHEN product_tier_historical IN ('Other', 'Support', 'Trueup')
                THEN 'Others'
            WHEN product_tier_historical = 'Not Applicable'
                THEN 'Not Applicable'
            ELSE NULL
        END AS product_deployment_type_legacy,
        
        -- Product Ranking
        CASE
            WHEN product_tier_historical IN ('SaaS - Gold', 'Self-Managed - Ultimate', 'SaaS - Ultimate', 'Dedicated - Ultimate')
                THEN 3
            WHEN product_tier_historical IN ('SaaS - Silver', 'Self-Managed - Premium', 'SaaS - Premium')
                THEN 2
            WHEN product_tier_historical IN ('SaaS - Bronze', 'Self-Managed - Starter')
                THEN 1
            ELSE 0
        END AS product_ranking,
        
        product_tier_active,
        product_delivery_type_active,
        product_deployment_type_active,
        product_category,
        effective_start_date,
        effective_end_date
        
    FROM tier_classification
),

final_tier_determination AS (
    SELECT
        product_rate_plan_id,
        product_rate_plan_name,
        product_tier_historical,
        
        -- Final Product Tier
        CASE 
            WHEN product_tier_historical LIKE ANY (
                '%Self-Managed - Starter%',
                '%Self-Managed - Premium%',
                '%Self-Managed - Ultimate%',
                '%SaaS - Ultimate%',
                '%SaaS - Premium%',
                '%Dedicated - Ultimate%'
            )
                THEN product_tier_legacy
            WHEN product_tier_active LIKE ANY ('%Legacy%', NULL, '', '%None%') 
                THEN product_tier_legacy
            WHEN effective_end_date < CURRENT_TIMESTAMP 
                THEN product_tier_legacy
            ELSE product_tier_active 
        END AS product_tier,

        -- Final Product Delivery Type
        CASE 
            WHEN product_tier_historical LIKE ANY (
                '%Self-Managed - Starter%',
                '%Self-Managed - Premium%',
                '%Self-Managed - Ultimate%',
                '%Other%',
                '%Support%'
            )
                THEN product_delivery_type_legacy
            WHEN product_tier_active LIKE ANY ('%Legacy%', NULL, '') 
                THEN product_delivery_type_legacy
            WHEN product_tier_historical LIKE '%Not Applicable%' AND product_delivery_type_active LIKE '%None%' 
                THEN product_delivery_type_legacy
            WHEN effective_end_date < CURRENT_TIMESTAMP 
                THEN product_delivery_type_legacy
            ELSE product_delivery_type_active 
        END AS product_delivery_type,

        -- Final Product Deployment Type
        CASE 
            WHEN product_tier_historical LIKE ANY (
                '%Self-Managed - Starter%',
                '%Self-Managed - Premium%',
                '%Self-Managed - Ultimate%',
                '%Other%',
                '%Support%'
            )
                THEN product_deployment_type_legacy
            WHEN product_tier_active LIKE ANY ('%Legacy%', NULL, '') 
                THEN product_deployment_type_legacy
            WHEN product_tier_historical LIKE '%Not Applicable%' AND product_deployment_type_active LIKE '%None%' 
                THEN product_deployment_type_legacy
            WHEN effective_end_date < CURRENT_TIMESTAMP 
                THEN product_deployment_type_legacy
            ELSE product_deployment_type_active 
        END AS product_deployment_type,
        
        product_category,
        product_ranking
        
    FROM tier_mapping
),

-- Reference v1 of prep_product_tier during initial deployment
common_product_tier AS (
    SELECT *
    FROM {{ ref('prep_product_tier') }}
),

-- Main join to build product detail
joined AS (
    SELECT
        -- ids
        zuora_product_rate_plan_charge.product_rate_plan_charge_id AS dim_product_detail_id,
        zuora_product.product_id,
        common_product_tier.dim_product_tier_id,
        zuora_product_rate_plan.product_rate_plan_id,
        zuora_product_rate_plan_charge.product_rate_plan_charge_id,

        -- fields
        zuora_product_rate_plan.product_rate_plan_name,
        zuora_product_rate_plan_charge.product_rate_plan_charge_name,
        zuora_product.product_name,
        zuora_product.sku AS product_sku,
        
        -- Tier information from inline logic
        final_tier_determination.product_tier_historical,
        SPLIT_PART(final_tier_determination.product_tier_historical, ' - ', -1) AS product_tier_historical_short,
        final_tier_determination.product_tier AS product_tier_name,
        SPLIT_PART(final_tier_determination.product_tier, ' - ', -1) AS product_tier_name_short,
        final_tier_determination.product_delivery_type,
        final_tier_determination.product_deployment_type,
        final_tier_determination.product_category,
        final_tier_determination.product_ranking,
        
        sfdc_zuora_product_rate_plan.product_category AS product_rate_plan_category,
        zuora_product_rate_plan_charge.charge_type,
        
        CASE
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE '%support%'
                THEN 'Support Only'
            ELSE 'Full Service'
        END AS service_type,
        
        LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE '%reporter access%' AS is_reporter_license,
        zuora_product.effective_start_date,
        zuora_product.effective_end_date,
        
        CASE
            WHEN LOWER(zuora_product_rate_plan.product_rate_plan_name) LIKE ANY ('%oss%', '%edu%')
                THEN TRUE
            ELSE FALSE
        END AS is_oss_or_edu_rate_plan,
        
        CASE
            WHEN zuora_product_rate_plan_charge.is_seat = FALSE 
            OR LOWER(zuora_product_rate_plan_charge.product_rate_plan_charge_name) LIKE '%administration%'
                THEN FALSE
            ELSE TRUE
        END AS is_licensed_user,
        
        CASE
            WHEN final_tier_determination.product_category != 'Base Products' THEN FALSE
            WHEN zuora_product_rate_plan_charge.product_rate_plan_charge_name IN (
                'Max Enrollment',
                'GitLab Dedicated for US Public Sector - Storage 10GB - 1 Year',
                '12x5 US Citizen Support - 3 Year',
                '12x5 US Citizen Support - Monthly',
                '12x5 US Citizen Support - 2 Year',
                '12x5 US Citizen Support - 1 Year',
                '[OSS Program] Self-Managed - Support - 1 Year',
                '24x7 US Citizen Support - 1 Year',
                '24x7 US Citizen Support - Monthly'
            )
                THEN FALSE
            WHEN LOWER(zuora_product_rate_plan_charge.product_rate_plan_charge_name) LIKE '%duo%'
                THEN FALSE
            ELSE 
                CASE
                    WHEN zuora_product_rate_plan_charge.is_seat = FALSE 
                    OR LOWER(zuora_product_rate_plan_charge.product_rate_plan_charge_name) LIKE '%administration%'
                        THEN FALSE
                    ELSE TRUE
                END
        END AS is_licensed_user_base_product,
        
        CASE
            WHEN is_licensed_user = TRUE AND is_licensed_user_base_product = FALSE THEN TRUE
            ELSE FALSE
        END AS is_licensed_user_add_on,
        
        CASE
            WHEN zuora_product_rate_plan_charge.is_seat = FALSE
            OR is_oss_or_edu_rate_plan = TRUE 
            OR LOWER(zuora_product_rate_plan_charge.product_rate_plan_charge_name) LIKE '%administration%' 
                THEN FALSE
            ELSE TRUE
        END AS is_arpu,
        
        zuora_product_rate_plan_charge.is_seat,
        MIN(zuora_product_rate_plan_charge_tier.price) AS billing_list_price,
        zuora_product_rate_plan_charge.charge_delivery_type,
        zuora_product_rate_plan_charge.charge_deployment_type,
        zuora_product_rate_plan_charge.charge_tier
        
    FROM zuora_product
    INNER JOIN sfdc_zuora_product 
        ON sfdc_zuora_product.zqu_sku = zuora_product.sku
    LEFT JOIN sfdc_zuora_product_rate_plan 
        ON sfdc_zuora_product.zqu_zproduct_id = sfdc_zuora_product_rate_plan.zqu_zproduct_id 
    INNER JOIN zuora_product_rate_plan
        ON zuora_product.product_id = zuora_product_rate_plan.product_id
        AND zuora_product_rate_plan.product_rate_plan_id = sfdc_zuora_product_rate_plan.zqu_zuora_id
    INNER JOIN zuora_product_rate_plan_charge
        ON zuora_product_rate_plan.product_rate_plan_id = zuora_product_rate_plan_charge.product_rate_plan_id
    INNER JOIN zuora_product_rate_plan_charge_tier
        ON zuora_product_rate_plan_charge.product_rate_plan_charge_id = zuora_product_rate_plan_charge_tier.product_rate_plan_charge_id
    INNER JOIN final_tier_determination
        ON zuora_product_rate_plan.product_rate_plan_id = final_tier_determination.product_rate_plan_id
    LEFT JOIN common_product_tier
        ON final_tier_determination.product_tier_historical = common_product_tier.product_tier_historical
        
    WHERE zuora_product.is_deleted = FALSE
        AND zuora_product_rate_plan_charge_tier.currency = 'USD'
        AND zuora_product_rate_plan_charge_tier.active = TRUE
    GROUP BY ALL
    ORDER BY 1, 3
),

final AS (
    -- Add annualized billing list price
    SELECT
        joined.*,
        
        -- Annual billing list price
        CASE
            WHEN LOWER(product_rate_plan_name) LIKE '%month%'
                OR LOWER(product_rate_plan_charge_name) LIKE '%month%'
                OR LOWER(product_name) LIKE '%month%'
                THEN (billing_list_price * 12)
            WHEN LOWER(product_rate_plan_name) LIKE '%2 year%'
                OR LOWER(product_rate_plan_charge_name) LIKE '%2 year%'
                OR LOWER(product_name) LIKE '%2 year%'
                THEN (billing_list_price / 2)
            WHEN LOWER(product_rate_plan_name) LIKE '%3 year%'
                OR LOWER(product_rate_plan_charge_name) LIKE '%3 year%'
                OR LOWER(product_name) LIKE '%3 year%'
                THEN (billing_list_price / 3)
            WHEN LOWER(product_rate_plan_name) LIKE '%4 year%'
                OR LOWER(product_rate_plan_charge_name) LIKE '%4 year%'
                OR LOWER(product_name) LIKE '%4 year%'
                THEN (billing_list_price / 4)
            WHEN LOWER(product_rate_plan_name) LIKE '%5 year%'
                OR LOWER(product_rate_plan_charge_name) LIKE '%5 year%'
                OR LOWER(product_name) LIKE '%5 year%'
                THEN (billing_list_price / 5)
            ELSE billing_list_price
        END AS annual_billing_list_price,
        
        -- Assignable feature set
        CASE
            WHEN product_rate_plan_category ILIKE '%Enterprise Agile Planning%'
                THEN 'Enterprise Agile Planning'
            WHEN product_rate_plan_category ILIKE '%Duo Pro%'
                THEN 'Duo Pro'
            WHEN product_rate_plan_category ILIKE '%Duo Enterprise%'
                THEN 'Duo Enterprise'
            WHEN product_rate_plan_category ILIKE '%Duo with Amazon Q%'
                THEN 'Duo with Amazon Q'
            WHEN product_rate_plan_category ILIKE ANY (
                '%Basic%', '%Bronze%', '%Starter%', '%Silver%', '%Premium%',
                '%Ultimate%', '%Dedicated%', '%Standard%', '%GitLab Enterprise Edition%'
            )
                THEN 'GitLab'
            ELSE NULL
        END AS assignable_feature_set
        
    FROM joined
)

{{ dbt_audit(
    cte_ref="final",
    created_by="@ischweickartDD",
    updated_by="@apiaseczna",
    created_date="2020-12-16",
    updated_date="2025-10-15"
) }}