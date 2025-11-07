WITH zuora_product AS (
    SELECT *
    FROM {{ ref('zuora_product_source') }}
),

zuora_product_rate_plan AS (
    SELECT *
    FROM {{ ref('zuora_product_rate_plan_source') }}
    WHERE is_deleted = FALSE
),

zuora_product_rate_plan_charge AS (
    SELECT *
    FROM {{ ref('zuora_product_rate_plan_charge_source') }}
),

-- Reference the seed file for manual overrides
product_tier_seed AS (
    SELECT 
        product_rate_plan_id,
        product_tier,
        product_delivery_type,
        product_deployment_type
    FROM {{ ref('product_level_deployment_delivery_tier') }}
),

-- Get charge-level tier information
charge_tier_data AS (
    SELECT
        zuora_product_rate_plan_charge.product_rate_plan_id,
        zuora_product_rate_plan_charge.charge_tier,
        zuora_product_rate_plan_charge.charge_delivery_type,
        zuora_product_rate_plan_charge.charge_deployment_type
    FROM zuora_product_rate_plan_charge
),

-- For each rate plan, find a non-"Not Applicable"/"None" tier if available
non_na_charge_tiers AS (
    SELECT 
        product_rate_plan_id,
        MAX(CASE 
            WHEN charge_tier NOT IN ('Not Applicable', 'None', '') 
            AND charge_tier IS NOT NULL 
            THEN charge_tier 
        END) AS non_na_charge_tier,
        MAX(CASE 
            WHEN charge_delivery_type NOT IN ('None', '') 
            AND charge_delivery_type IS NOT NULL 
            THEN charge_delivery_type 
        END) AS non_na_delivery_type,
        MAX(CASE 
            WHEN charge_deployment_type NOT IN ('None', '') 
            AND charge_deployment_type IS NOT NULL 
            THEN charge_deployment_type 
        END) AS non_na_deployment_type
    FROM charge_tier_data
    GROUP BY product_rate_plan_id
),

-- Resolve charge-level tiers (use non-NA if available, otherwise original)
charge_tier_resolved AS (
    SELECT
        charge_tier_data.product_rate_plan_id,
        COALESCE(
            non_na_charge_tiers.non_na_charge_tier, 
            charge_tier_data.charge_tier
        ) AS resolved_charge_tier,
        COALESCE(
            non_na_charge_tiers.non_na_delivery_type, 
            charge_tier_data.charge_delivery_type
        ) AS resolved_delivery_type,
        COALESCE(
            non_na_charge_tiers.non_na_deployment_type, 
            charge_tier_data.charge_deployment_type
        ) AS resolved_deployment_type
    FROM charge_tier_data
    LEFT JOIN non_na_charge_tiers 
        ON charge_tier_data.product_rate_plan_id = non_na_charge_tiers.product_rate_plan_id
),

-- Roll up to rate plan level (one row per rate plan)
rate_plan_tier_from_charges AS (
    SELECT
        product_rate_plan_id,
        MAX(resolved_charge_tier) AS charge_tier,
        MAX(resolved_delivery_type) AS charge_delivery_type,
        MAX(resolved_deployment_type) AS charge_deployment_type
    FROM charge_tier_resolved
    GROUP BY product_rate_plan_id
),

-- Main tier classification logic
legacy_plans AS (
    SELECT
      zuora_product_rate_plan.product_rate_plan_id,
      zuora_product_rate_plan.product_rate_plan_name,
      
      -- Product Tier Historical Logic (the big CASE statement)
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
                                                                        'GitLab Service Package'
                                                                      , 'Custom Service Package - Fixed Fee (Ecosystem)'
                                                                      , 'Custom Service Package - Fixed Fee'
                                                                      , 'Custom Service Package - Fixed Fee ($330 per hour)'
                                                                      , 'Custom Service Package - Fixed Fee ($330 per hour) (Ecosystem)'
                                                                      , 'Implementation Services Quick Start'
                                                                      , 'Implementation Support'
                                                                      , 'Support Package'
                                                                      , 'Admin Training'
                                                                      , 'CI/CD Training'
                                                                      , 'GitLab Project Management Training'
                                                                      , 'GitLab with Git Basics Training'
                                                                      , 'Travel Expenses'
                                                                      , 'Training Workshop'
                                                                      , 'GitLab for Project Managers Training - Remote'
                                                                      , 'GitLab with Git Basics Training - Remote'
                                                                      , 'GitLab for System Administrators Training - Remote'
                                                                      , 'GitLab CI/CD Training - Remote'
                                                                      , 'InnerSourcing Training - Remote for your team'
                                                                      , 'GitLab DevOps Fundamentals Training'
                                                                      , 'Self-Managed Rapid Results Consulting'
                                                                      , 'Gitlab.com Rapid Results Consulting'
                                                                      , 'GitLab Security Essentials Training - Remote Delivery'
                                                                      , 'InnerSourcing Training - At your site'
                                                                      , 'Migration+'
                                                                      , 'One Time Discount'
                                                                      , 'LDAP Integration'
                                                                      , 'Dedicated Implementation Services'
                                                                      , 'Quick Start without HA, less than 500 users'
                                                                      , 'Jenkins Integration'
                                                                      , 'Hourly Consulting'
                                                                      , 'JIRA Integration'
                                                                      , 'Custom PS Education Services'
                                                                      , 'GitLab CI/CD Training - Onsite'
                                                                      , 'GitLab DevSecOps Fundamentals Training - Remote'
                                                                      , 'GitLab Agile Portfolio Management Training - Remote'
                                                                      , 'GitLab System Administration Training - Onsite'
                                                                      , 'GitLab Agile Portfolio Management Training - Onsite'
                                                                      , 'GitLab Security Essentials Training - Remote'
                                                                      , 'GitLab with Git Fundamentals Training - Onsite'
                                                                      , 'GitLab with Git Fundamentals Training - Remote'
                                                                      , 'Implementation QuickStart - GitLab.com'
                                                                      , 'GitLab Security Essentials Training - Onsite'
                                                                      , 'Implementation QuickStart - Self Managed (HA)'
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
      
      -- Three-tier priority for active tier values (ONLY for tier, delivery, deployment)
      -- Priority 1: Seed file, Priority 2: Charge data, Priority 3: Product data
      COALESCE(
        product_tier_seed.product_delivery_type,
        NULLIF(rate_plan_tier_from_charges.charge_delivery_type, 'None'),
        NULLIF(zuora_product.product_delivery_type, 'None')
      ) AS product_delivery_type_active,
      
      COALESCE(
        product_tier_seed.product_deployment_type,
        NULLIF(rate_plan_tier_from_charges.charge_deployment_type, 'None'),
        NULLIF(zuora_product.product_deployment_type, 'None')
      ) AS product_deployment_type_active,
      
      COALESCE(
        product_tier_seed.product_tier,
        NULLIF(rate_plan_tier_from_charges.charge_tier, 'None'),
        NULLIF(rate_plan_tier_from_charges.charge_tier, 'Not Applicable'),
        NULLIF(zuora_product.product_tier, 'None'),
        NULLIF(zuora_product.product_tier, 'Legacy')
      ) AS product_tier_active,
      
      zuora_product.category AS product_category,
      
      zuora_product_rate_plan.effective_start_date,
      zuora_product_rate_plan.effective_end_date
      
    FROM zuora_product_rate_plan
    INNER JOIN zuora_product
      ON zuora_product_rate_plan.product_id = zuora_product.product_id
    LEFT JOIN product_tier_seed
      ON zuora_product_rate_plan.product_rate_plan_id = product_tier_seed.product_rate_plan_id
    LEFT JOIN rate_plan_tier_from_charges
      ON zuora_product_rate_plan.product_rate_plan_id = rate_plan_tier_from_charges.product_rate_plan_id
),

-- Derive legacy fields from product_tier_historical
legacy_plans_with_derived AS (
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
        
    FROM legacy_plans
),

final AS (
    SELECT DISTINCT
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
          '%Dedicated - Ultimate%',
          '%Support%'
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
      product_ranking,
      effective_start_date,
      effective_end_date
      
   FROM legacy_plans_with_derived
)

{{ dbt_audit(
    cte_ref="final",
    created_by="@ischweickartDD",
    updated_by="@apiaseczna",
    created_date="2020-12-14",
    updated_date="2025-10-22"
) }}