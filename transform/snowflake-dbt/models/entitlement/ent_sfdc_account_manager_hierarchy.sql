{{
  config(
    materialized='table',
    tags=["mnpi_exception"],
    snowflake_warehouse=generate_warehouse_name('XL')
  )
}}

{{ simple_cte([
    ('mart_crm_account', 'mart_crm_account'),
    ('dim_crm_user', 'dim_crm_user'),
    ('ent_sfdc_geo_pubsec_segment', 'ent_sfdc_geo_pubsec_segment')
]) }},

manager_chain AS (
    -- Get all management relationships including direct ownership
    SELECT 
        a.dim_crm_account_id,
        -- Direct owners
        u.user_email AS direct_owner_email,
        -- Manager chain
        m1.user_email AS manager_l1_email,
        m2.user_email AS manager_l2_email,
        m3.user_email AS manager_l3_email,
        a.parent_crm_account_geo_pubsec_segment
    FROM mart_crm_account a
    -- Join for direct owners (AE, BDR, TAM)
    LEFT JOIN dim_crm_user u
        ON u.dim_crm_user_id IN (
            a.crm_account_owner_id, 
            a.crm_sales_dev_rep_id, 
            a.technical_account_manager_id
        )
        AND u.is_active = TRUE
    -- Management chain
    LEFT JOIN dim_crm_user m1 
        ON u.manager_id = m1.dim_crm_user_id 
        AND m1.is_active = TRUE
    LEFT JOIN dim_crm_user m2 
        ON m1.manager_id = m2.dim_crm_user_id 
        AND m2.is_active = TRUE
    LEFT JOIN dim_crm_user m3 
        ON m2.manager_id = m3.dim_crm_user_id 
        AND m3.is_active = TRUE
    WHERE a.is_deleted = FALSE
),

all_owners AS (
    -- Get all ownership relationships
    SELECT DISTINCT
        dim_crm_account_id,
        parent_crm_account_geo_pubsec_segment,
        email,
        'account_ownership' AS entitlement_basis
    FROM manager_chain
    UNPIVOT(
        email FOR owner_type IN (
            direct_owner_email,
            manager_l1_email,
            manager_l2_email,
            manager_l3_email
        )
    )
    WHERE email IS NOT NULL
),

owner_list AS (
    -- Get list of all owners to exclude from geo access
    SELECT DISTINCT 
        email AS user_email
    FROM all_owners
),

geo_access AS (
    -- Get geo access ONLY for users who are never owners
    SELECT DISTINCT
        mca.dim_crm_account_id,
        esg.user_email,
        esg.geo_pubsec_segment,
        'geo' AS entitlement_basis
    FROM mart_crm_account mca
    JOIN ent_sfdc_geo_pubsec_segment esg
        ON esg.geo_pubsec_segment = mca.parent_crm_account_geo_pubsec_segment
    LEFT JOIN owner_list ol
        ON esg.user_email = ol.user_email
    WHERE ol.user_email IS NULL  -- Only include users who are never owners
        AND mca.is_deleted = FALSE
),

final AS (
    -- Combine ownership and geo access
    SELECT 
        dim_crm_account_id,
        email AS user_email,
        parent_crm_account_geo_pubsec_segment AS geo_pubsec_segment,
        entitlement_basis
    FROM all_owners

    UNION ALL

    SELECT 
        dim_crm_account_id,
        user_email,
        geo_pubsec_segment,
        entitlement_basis
    FROM geo_access
)

SELECT *
FROM final