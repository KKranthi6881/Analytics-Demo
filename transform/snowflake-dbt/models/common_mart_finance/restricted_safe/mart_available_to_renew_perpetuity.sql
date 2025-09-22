{{ config(
    materialized="table",
    tags=["mnpi"]
) }}

{{ simple_cte([
    ('fct_available_to_renew', 'fct_available_to_renew'),
    ('dim_date', 'dim_date')
]) }},

fct_available_to_renew_term_length AS (
    SELECT
        --Primary Key
        {{ dbt_utils.generate_surrogate_key(['subscription_charges.dim_charge_id' ]) }} AS primary_key,
        md5(cast(coalesce(cast(fct_available_to_renew.dim_charge_id as TEXT), '_dbt_utils_surrogate_key_null_') as TEXT)) AS primary_key,
        fct_available_to_renew.dim_charge_id                                              AS dim_charge_id,

        --Date dimensions  
        dim_date.fiscal_quarter_name_fy                 AS fiscal_quarter_name_fy, 
        dim_date.fiscal_year                            AS fiscal_year,

        --Foreign Keys
        fct_available_to_renew.dim_crm_account_id         AS dim_crm_account_id, 
        fct_available_to_renew.dim_crm_opportunity_id     AS dim_crm_opportunity_id,
        fct_available_to_renew.dim_subscription_id        AS dim_subscription_id, 
        fct_available_to_renew.subscription_name          AS subscription_name,
        fct_available_to_renew.dim_billing_account_id     AS dim_billing_account_id,
        fct_available_to_renew.dim_product_detail_id      AS dim_product_detail_id,
        fct_available_to_renew.dim_parent_crm_account_id  AS dim_parent_crm_account_id,
        fct_available_to_renew.dim_crm_user_id            AS dim_crm_user_id,

        --Other attributes
        fct_available_to_renew.renewal_subscription_name  AS renewal_subscription_name,
        fct_available_to_renew.renewal_month              AS renewal_month,
        fct_available_to_renew.parent_crm_account_name    AS parent_crm_account_name,

        --User info
        fct_available_to_renew.user_name                  AS user_name,

        --User geo-related attributes
        fct_available_to_renew.crm_user_sales_segment     AS crm_user_sales_segment,
        fct_available_to_renew.crm_user_geo               AS crm_user_geo,
        fct_available_to_renew.crm_user_region            AS crm_user_region,
        fct_available_to_renew.crm_user_area              AS crm_user_area,
        
        --ATR related attributes including Seat Quantity & ARR 
        fct_available_to_renew.ATR_term_start_date        AS ATR_term_start_date,
        fct_available_to_renew.ATR_term_end_date          AS ATR_term_end_date,
        DATEDIFF(MONTH, ATR_term_start_date, ATR_term_end_date)       AS atr_term_length_months,
        fct_available_to_renew.quantity                   AS quantity,
        SUM(fct_available_to_renew.ARR)                   AS ARR,
        
        --New flag for latest ATR term end date per subscription
        CASE 
            WHEN fct_available_to_renew.renewal_subscription_name = '' 
                AND fct_available_to_renew.ATR_term_end_date = MAX(fct_available_to_renew.ATR_term_end_date) 
                     OVER (PARTITION BY fct_available_to_renew.subscription_name) 
            THEN TRUE 
            ELSE FALSE 
        END AS is_latest_atr_term_end_date,
        FALSE AS is_perpetual

    FROM fct_available_to_renew 
    LEFT JOIN dim_date
        ON fct_available_to_renew.ATR_term_end_date = dim_date.date_day 
    GROUP BY {{ dbt_utils.group_by(n=24) }}
    ORDER BY RENEWAL_MONTH DESC
),

-- First projection - CTE to create projected records for latest ATR terms
projected_atr_records_1 AS (
    SELECT
        md5(cast(coalesce(cast(fct_available_to_renew_term_length.dim_charge_id as TEXT) || '_projected_1', '_dbt_utils_surrogate_key_null_') as TEXT)) AS primary_key,
        fct_available_to_renew_term_length.dim_charge_id,
        
        -- Date dimensions calculated based on new ATR_term_end_date
        dim_date.fiscal_quarter_name_fy,  -- Get fiscal quarter from the new end date
        dim_date.fiscal_year,              -- Get fiscal year from the new end date
        
        -- Foreign Keys
        fct_available_to_renew_term_length.dim_crm_account_id,
        fct_available_to_renew_term_length.dim_crm_opportunity_id,
        fct_available_to_renew_term_length.dim_subscription_id,
        fct_available_to_renew_term_length.subscription_name,
        fct_available_to_renew_term_length.dim_billing_account_id,
        fct_available_to_renew_term_length.dim_product_detail_id,
        fct_available_to_renew_term_length.dim_parent_crm_account_id,
        fct_available_to_renew_term_length.dim_crm_user_id,
        
        -- Other attributes
        fct_available_to_renew_term_length.renewal_subscription_name,
        DATEADD(MONTH, fct_available_to_renew_term_length.atr_term_length_months, fct_available_to_renew_term_length.renewal_month) AS renewal_month,  
        fct_available_to_renew_term_length.parent_crm_account_name,
        
        -- User info
        fct_available_to_renew_term_length.user_name,
        
        -- User geo-related attributes
        fct_available_to_renew_term_length.crm_user_sales_segment,
        fct_available_to_renew_term_length.crm_user_geo,
        fct_available_to_renew_term_length.crm_user_region,
        fct_available_to_renew_term_length.crm_user_area,
        
        -- ATR related attributes with shifted dates
        DATEADD(MONTH, fct_available_to_renew_term_length.atr_term_length_months, fct_available_to_renew_term_length.ATR_term_start_date) AS ATR_term_start_date,  -- Add months to start date
        DATEADD(MONTH, fct_available_to_renew_term_length.atr_term_length_months, fct_available_to_renew_term_length.ATR_term_end_date) AS ATR_term_end_date,      -- Add months to end date
        fct_available_to_renew_term_length.atr_term_length_months,  -- Term length remains the same
        fct_available_to_renew_term_length.quantity,                 -- Quantity remains the same
        fct_available_to_renew_term_length.ARR,                      -- ARR remains the same
        
        -- Flag for the projected records
        FALSE AS is_latest_atr_term_end_date, -- Set to FALSE as these are projections
        TRUE AS is_perpetual
        
    FROM fct_available_to_renew_term_length
    LEFT JOIN dim_date
        ON DATEADD(MONTH, fct_available_to_renew_term_length.atr_term_length_months, fct_available_to_renew_term_length.ATR_term_end_date) = dim_date.date_day  -- Join on the new projected end date
    WHERE fct_available_to_renew_term_length.is_latest_atr_term_end_date = TRUE  -- Only take records with the latest ATR term end date
        AND fct_available_to_renew_term_length.ATR_term_end_date >= CURRENT_DATE() -- Only include if the term end date is in the future
),

-- Second projection based on first projection
projected_atr_records_2 AS (
    SELECT
        -- Generate new primary key for projected records
        md5(cast(coalesce(cast(projected_atr_records_1.dim_charge_id as TEXT) || '_projected_2', '_dbt_utils_surrogate_key_null_') as TEXT)) AS primary_key,
        projected_atr_records_1.dim_charge_id,
        
        -- Date dimensions calculated based on new ATR_term_end_date
        dim_date.fiscal_quarter_name_fy,  -- Get fiscal quarter from the new end date
        dim_date.fiscal_year,              -- Get fiscal year from the new end date
        
        -- Foreign Keys
        projected_atr_records_1.dim_crm_account_id,
        projected_atr_records_1.dim_crm_opportunity_id,
        projected_atr_records_1.dim_subscription_id,
        projected_atr_records_1.subscription_name,
        projected_atr_records_1.dim_billing_account_id,
        projected_atr_records_1.dim_product_detail_id,
        projected_atr_records_1.dim_parent_crm_account_id,
        projected_atr_records_1.dim_crm_user_id,
        
        -- Other attributes
        projected_atr_records_1.renewal_subscription_name,
        DATEADD(MONTH, projected_atr_records_1.atr_term_length_months, projected_atr_records_1.renewal_month) AS renewal_month,
        projected_atr_records_1.parent_crm_account_name,
        
        -- User info 
        projected_atr_records_1.user_name,
        
        -- User geo-related attributes 
        projected_atr_records_1.crm_user_sales_segment,
        projected_atr_records_1.crm_user_geo,
        projected_atr_records_1.crm_user_region,
        projected_atr_records_1.crm_user_area,
        
        -- ATR related attributes with shifted dates
        DATEADD(MONTH, projected_atr_records_1.atr_term_length_months, projected_atr_records_1.ATR_term_start_date) AS ATR_term_start_date,
        DATEADD(MONTH, projected_atr_records_1.atr_term_length_months, projected_atr_records_1.ATR_term_end_date) AS ATR_term_end_date,
        projected_atr_records_1.atr_term_length_months,
        projected_atr_records_1.quantity,
        projected_atr_records_1.ARR,
        
        -- Flags
        FALSE AS is_latest_atr_term_end_date, -- Flag remains FALSE for projections
        TRUE AS is_perpetual
        
    FROM projected_atr_records_1
    LEFT JOIN dim_date
        ON DATEADD(MONTH, projected_atr_records_1.atr_term_length_months, projected_atr_records_1.ATR_term_end_date) = dim_date.date_day
),

-- Third projection based on second projection
projected_atr_records_3 AS (
    SELECT
        -- Generate new primary key for projected records
        md5(cast(coalesce(cast(projected_atr_records_2.dim_charge_id as TEXT) || '_projected_3', '_dbt_utils_surrogate_key_null_') as TEXT)) AS primary_key,
        projected_atr_records_2.dim_charge_id,
        
        -- Date dimensions calculated based on new ATR_term_end_date
        dim_date.fiscal_quarter_name_fy,
        dim_date.fiscal_year,
        
        -- Foreign Keys
        projected_atr_records_2.dim_crm_account_id,
        projected_atr_records_2.dim_crm_opportunity_id,
        projected_atr_records_2.dim_subscription_id,
        projected_atr_records_2.subscription_name,
        projected_atr_records_2.dim_billing_account_id,
        projected_atr_records_2.dim_product_detail_id,
        projected_atr_records_2.dim_parent_crm_account_id,
        projected_atr_records_2.dim_crm_user_id,
        
        -- Other attributes
        projected_atr_records_2.renewal_subscription_name,
        DATEADD(MONTH, projected_atr_records_2.atr_term_length_months, projected_atr_records_2.renewal_month) AS renewal_month,
        projected_atr_records_2.parent_crm_account_name,
        
        -- User info 
        projected_atr_records_2.user_name,
        
        -- User geo-related attributes 
        projected_atr_records_2.crm_user_sales_segment,
        projected_atr_records_2.crm_user_geo,
        projected_atr_records_2.crm_user_region,
        projected_atr_records_2.crm_user_area,
        
        -- ATR related attributes with shifted dates
        DATEADD(MONTH, projected_atr_records_2.atr_term_length_months, projected_atr_records_2.ATR_term_start_date) AS ATR_term_start_date,
        DATEADD(MONTH, projected_atr_records_2.atr_term_length_months, projected_atr_records_2.ATR_term_end_date) AS ATR_term_end_date,
        projected_atr_records_2.atr_term_length_months,
        projected_atr_records_2.quantity,
        projected_atr_records_2.ARR,
        
        -- Flags
        FALSE AS is_latest_atr_term_end_date, -- Flag remains FALSE for projections
        TRUE AS is_perpetual
        
    FROM projected_atr_records_2
    LEFT JOIN dim_date
        ON DATEADD(MONTH, projected_atr_records_2.atr_term_length_months, projected_atr_records_2.ATR_term_end_date) = dim_date.date_day
),

-- Fourth projection based on third projection
projected_atr_records_4 AS (
    SELECT
        -- Generate new primary key for projected records
        md5(cast(coalesce(cast(projected_atr_records_3.dim_charge_id as TEXT) || '_projected_4', '_dbt_utils_surrogate_key_null_') as TEXT)) AS primary_key,
        projected_atr_records_3.dim_charge_id,
        
        -- Date dimensions calculated based on new ATR_term_end_date
        dim_date.fiscal_quarter_name_fy,
        dim_date.fiscal_year,
        
        -- Foreign Keys
        projected_atr_records_3.dim_crm_account_id,
        projected_atr_records_3.dim_crm_opportunity_id,
        projected_atr_records_3.dim_subscription_id,
        projected_atr_records_3.subscription_name,
        projected_atr_records_3.dim_billing_account_id,
        projected_atr_records_3.dim_product_detail_id,
        projected_atr_records_3.dim_parent_crm_account_id,
        projected_atr_records_3.dim_crm_user_id,
        
        -- Other attributes
        projected_atr_records_3.renewal_subscription_name,
        DATEADD(MONTH, projected_atr_records_3.atr_term_length_months, projected_atr_records_3.renewal_month) AS renewal_month,
        projected_atr_records_3.parent_crm_account_name,
        
        -- User info
        projected_atr_records_3.user_name,
        
        -- User geo-related attributes 
        projected_atr_records_3.crm_user_sales_segment,
        projected_atr_records_3.crm_user_geo,
        projected_atr_records_3.crm_user_region,
        projected_atr_records_3.crm_user_area,
        
        -- ATR related attributes with shifted dates
        DATEADD(MONTH, projected_atr_records_3.atr_term_length_months, projected_atr_records_3.ATR_term_start_date) AS ATR_term_start_date,
        DATEADD(MONTH, projected_atr_records_3.atr_term_length_months, projected_atr_records_3.ATR_term_end_date) AS ATR_term_end_date,
        projected_atr_records_3.atr_term_length_months,
        projected_atr_records_3.quantity,
        projected_atr_records_3.ARR,
        
        -- Flags
        FALSE AS is_latest_atr_term_end_date, -- Flag remains FALSE for projections
        TRUE AS is_perpetual
        
    FROM projected_atr_records_3
    LEFT JOIN dim_date
        ON DATEADD(MONTH, projected_atr_records_3.atr_term_length_months, projected_atr_records_3.ATR_term_end_date) = dim_date.date_day
),

-- Fifth projection based on fourth projection
projected_atr_records_5 AS (
    SELECT
        -- Generate new primary key for projected records
        md5(cast(coalesce(cast(projected_atr_records_4.dim_charge_id as TEXT) || '_projected_5', '_dbt_utils_surrogate_key_null_') as TEXT)) AS primary_key,
        projected_atr_records_4.dim_charge_id,
        
        -- Date dimensions calculated based on new ATR_term_end_date
        dim_date.fiscal_quarter_name_fy,
        dim_date.fiscal_year,
        
        -- Foreign Keys 
        projected_atr_records_4.dim_crm_account_id,
        projected_atr_records_4.dim_crm_opportunity_id,
        projected_atr_records_4.dim_subscription_id,
        projected_atr_records_4.subscription_name,
        projected_atr_records_4.dim_billing_account_id,
        projected_atr_records_4.dim_product_detail_id,
        projected_atr_records_4.dim_parent_crm_account_id,
        projected_atr_records_4.dim_crm_user_id,
        
        -- Other attributes
        projected_atr_records_4.renewal_subscription_name,
        DATEADD(MONTH, projected_atr_records_4.atr_term_length_months, projected_atr_records_4.renewal_month) AS renewal_month,
        projected_atr_records_4.parent_crm_account_name,
        
        -- User info 
        projected_atr_records_4.user_name,
        
        -- User geo-related attributes 
        projected_atr_records_4.crm_user_sales_segment,
        projected_atr_records_4.crm_user_geo,
        projected_atr_records_4.crm_user_region,
        projected_atr_records_4.crm_user_area,
        
        -- ATR related attributes with shifted dates
        DATEADD(MONTH, projected_atr_records_4.atr_term_length_months, projected_atr_records_4.ATR_term_start_date) AS ATR_term_start_date,
        DATEADD(MONTH, projected_atr_records_4.atr_term_length_months, projected_atr_records_4.ATR_term_end_date) AS ATR_term_end_date,
        projected_atr_records_4.atr_term_length_months,
        projected_atr_records_4.quantity,
        projected_atr_records_4.ARR,
        
        -- Flags
        FALSE AS is_latest_atr_term_end_date, -- Flag remains FALSE for projections
        TRUE AS is_perpetual
        
    FROM projected_atr_records_4
    LEFT JOIN dim_date
        ON DATEADD(MONTH, projected_atr_records_4.atr_term_length_months, projected_atr_records_4.ATR_term_end_date) = dim_date.date_day
),

-- Union the original results with all projected records
combined_results AS (
    SELECT * FROM fct_available_to_renew_term_length
    
    UNION ALL
    
    SELECT * FROM projected_atr_records_1
    
    UNION ALL
    
    SELECT * FROM projected_atr_records_2
    
    UNION ALL
    
    SELECT * FROM projected_atr_records_3
    
    UNION ALL
    
    SELECT * FROM projected_atr_records_4
    
    UNION ALL
    
    SELECT * FROM projected_atr_records_5
)

-- Filter to only show current fiscal year + 5 years
SELECT 
    *
FROM combined_results
WHERE fiscal_year <= (SELECT fiscal_year FROM dim_date WHERE date_day = CURRENT_DATE()) + 5
ORDER BY renewal_month DESC, subscription_name, ATR_term_end_date