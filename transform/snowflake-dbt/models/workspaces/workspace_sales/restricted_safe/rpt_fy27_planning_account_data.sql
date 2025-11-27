{{
  simple_cte([
    ('prep_ptpt_scores_by_user', 'prep_ptpt_scores_by_user'),
    ('prep_ptpf_scores_by_user', 'prep_ptpf_scores_by_user'),
    ('prep_ptpl_scores_by_user', 'prep_ptpl_scores_by_user'),
    ('fct_available_to_renew', 'fct_available_to_renew'),
    ('mart_crm_account', 'mart_crm_account'),
    ('mart_crm_opportunity', 'mart_crm_opportunity'),
    ('mart_marketing_contact_no_pii', 'mart_marketing_contact_no_pii'),
    ('mart_arr', 'mart_arr'),
    ('rpt_product_usage_health_score', 'rpt_product_usage_health_score'),
    ('rpt_product_usage_health_score_account_roll_up', 'rpt_product_usage_health_score_account_roll_up'),
    ('dim_crm_account_daily_snapshot', 'dim_crm_account_daily_snapshot')
  ])
}},

child_exceptions AS (

  SELECT *
  FROM {{ ref('sheetload_child_account_exceptions_fy27_planning') }}
  WHERE dim_crm_account_id IS NOT NULL

),

parent_exceptions AS (

  SELECT *
  FROM {{ ref('sheetload_parent_account_exceptions_fy27_planning') }}
  WHERE global_ultimate_parent_account_id IS NOT NULL

),

-- Raw Salesforce account data - required for various fields
account AS (
  SELECT *
  FROM {{ source('salesforce', 'account') }}
),

user AS (
  SELECT *
  FROM {{ source('salesforce', 'user')}}
),

dnb AS (
  SELECT
    dnbconnect__dunsnumber__c AS duns_number,
    primindustcode_ussicv4__c AS sic_code
  FROM {{ source('salesforce', 'dnb_connect_company_profile') }}
  WHERE dnbconnect__dunsnumber__c IS NOT NULL
  QUALIFY ROW_NUMBER() OVER (PARTITION BY dnbconnect__dunsnumber__c ORDER BY primindustcode_ussicv4__c) = 1
),

-- Calculate developer percentages by industry and segment
dev_percentages_raw AS (
  SELECT
    subq.parent_lam_industry_acct_heirarchy__c AS industry,
    subq.parent_crm_account_sales_segment      AS segment,
    ROUND(
      MEDIAN(
        subq.parent_lam_max_decision_makers_linkedin__c * 100.0
        / subq.parent_crm_account_max_family_employee
      ),
      2
    )                                          AS median_dev_pct
  FROM (
    SELECT DISTINCT
      l.parentid,
      l.parent_lam_industry_acct_heirarchy__c,
      s.parent_crm_account_sales_segment,
      l.parent_lam_max_decision_makers_linkedin__c,
      s.parent_crm_account_max_family_employee
    FROM account AS l
    INNER JOIN dim_crm_account_daily_snapshot AS s
      ON l.id = s.dim_crm_account_id
    WHERE s.snapshot_date = '2024-05-24'
      AND s.parent_crm_account_max_family_employee > 0
      AND l.parent_lam_max_decision_makers_linkedin__c > 0
      AND l.parent_lam_max_decision_makers_linkedin__c < s.parent_crm_account_max_family_employee
      AND s.parent_crm_account_sales_segment IN ('Mid-Market', 'Large', 'SMB', 'PubSec')
      AND l.parentid IS NOT NULL
      AND l.parent_lam_industry_acct_heirarchy__c IS NOT NULL
  ) AS subq
  GROUP BY
    subq.parent_lam_industry_acct_heirarchy__c,
    subq.parent_crm_account_sales_segment
),

dev_percentages AS (
  SELECT
    raw.industry,
    raw.segment,
    CASE
      WHEN raw.segment = 'PubSec' THEN 5.82
      WHEN raw.segment = 'SMB' THEN COALESCE(mm.median_dev_pct, raw.median_dev_pct)
      ELSE raw.median_dev_pct
    END AS median_dev_pct
  FROM dev_percentages_raw AS raw
  LEFT JOIN dev_percentages_raw AS mm
    ON raw.industry = mm.industry
      AND mm.segment = 'Mid-Market'
      AND raw.segment = 'SMB'
),

country_codes AS (
  -- Country/state name and code mapping - deduplicated to prevent exploding joins
  SELECT DISTINCT
    billingcountrycode,
    billingcountry,
    billingstate,
    billingstatecode
  FROM account
  WHERE (
      (billingcountrycode IN ('AU', 'BR', 'CA', 'CN', 'IN', 'IR', 'IT', 'MX', 'US') AND billingstatecode IS NOT NULL)
      OR billingcountrycode NOT IN ('AU', 'BR', 'CA', 'CN', 'IN', 'IR', 'IT', 'MX', 'US')
    )
),

global_ultimate_account AS (
  -- Get global ultimate account id and country
  SELECT DISTINCT
    account.id   AS global_ultimate_parent_account_id,
    account.name AS global_ultimate_parent_account_name,
    user.name AS current_global_account_owner_name,
    trachier__primary_master_account__c,
    account.REVENUE__C AS parent_revenue,

    --use updated ZI data when available if there is no override
    CASE 
    WHEN account_country_manual_admin__c IS NOT NULL 
      AND account_state_manual_admin__c IS NOT NULL 
      AND account_city_manual_admin__c IS NOT NULL 
      AND account_zip_manual_admin__c IS NOT NULL
      AND account_country_manual_admin__c = country_codes.billingcountry
    THEN 'address override'
    WHEN zi_country__c IS NOT NULL 
      AND zi_state_province__c IS NOT NULL 
      AND zi_city__c IS NOT NULL 
      AND zi_zip_postal_code__c IS NOT NULL
      AND zi_country__c = country_codes.billingcountry
    THEN 'zoominfo'
    ELSE 'current address'
  END AS address_source,
  
  -- Country
  CASE 
    WHEN account_country_manual_admin__c IS NOT NULL 
      AND account_state_manual_admin__c IS NOT NULL 
      AND account_city_manual_admin__c IS NOT NULL 
      AND account_zip_manual_admin__c IS NOT NULL
      AND account_country_manual_admin__c = country_codes.billingcountry
    THEN country_codes.billingcountrycode
    WHEN zi_country__c IS NOT NULL 
      AND zi_state_province__c IS NOT NULL 
      AND zi_city__c IS NOT NULL 
      AND zi_zip_postal_code__c IS NOT NULL
      AND zi_country__c = country_codes.billingcountry
    THEN country_codes.billingcountrycode
    ELSE account.billingcountrycode
  END AS global_ultimate_billingcountrycode,
  
  -- State
  CASE 
    WHEN account_country_manual_admin__c IS NOT NULL 
      AND account_state_manual_admin__c IS NOT NULL 
      AND account_city_manual_admin__c IS NOT NULL 
      AND account_zip_manual_admin__c IS NOT NULL
      AND account_state_manual_admin__c = country_codes.billingstate
    THEN country_codes.billingstatecode
    WHEN zi_country__c IS NOT NULL 
      AND zi_state_province__c IS NOT NULL 
      AND zi_city__c IS NOT NULL 
      AND zi_zip_postal_code__c IS NOT NULL
      AND zi_state_province__c = country_codes.billingstate
    THEN country_codes.billingstatecode
    ELSE account.billingstatecode
  END AS global_ultimate_billingstatecode,
  
  -- City
  CASE 
    WHEN account_country_manual_admin__c IS NOT NULL 
      AND account_state_manual_admin__c IS NOT NULL 
      AND account_city_manual_admin__c IS NOT NULL 
      AND account_zip_manual_admin__c IS NOT NULL 
    THEN account_city_manual_admin__c
    WHEN zi_country__c IS NOT NULL 
      AND zi_state_province__c IS NOT NULL 
      AND zi_city__c IS NOT NULL 
      AND zi_zip_postal_code__c IS NOT NULL
      AND zi_country__c = country_codes.billingcountry
    THEN zi_city__c
    ELSE billingcity
  END AS global_ultimate_billingcity,
  
  -- Zip/Postal Code
  CASE 
    WHEN account_country_manual_admin__c IS NOT NULL 
      AND account_state_manual_admin__c IS NOT NULL 
      AND account_city_manual_admin__c IS NOT NULL 
      AND account_zip_manual_admin__c IS NOT NULL 
    THEN account_zip_manual_admin__c
    WHEN zi_country__c IS NOT NULL 
      AND zi_state_province__c IS NOT NULL 
      AND zi_city__c IS NOT NULL 
      AND zi_zip_postal_code__c IS NOT NULL
      AND zi_country__c = country_codes.billingcountry
    THEN zi_zip_postal_code__c
    ELSE billingpostalcode
  END AS global_ultimate_billingpostalcode

  FROM account
  LEFT JOIN user
    ON account.ownerid = user.id
  LEFT JOIN country_codes
    ON (
      account.billingcountrycode = country_codes.billingcountrycode
      AND (account.billingstatecode = country_codes.billingstatecode OR country_codes.billingstatecode IS NULL)
    )
  WHERE trachier__duns_global_ultimate_parent__c IS NULL
    AND NOT isdeleted
),

child_account AS (
  -- Get child account id and country
  SELECT
    account.id   AS child_account_id,
    account.name AS child_account_name,
    user.name AS current_child_account_owner_name,

    --use updated ZI data when available if there is no override
    CASE 
    WHEN account_country_manual_admin__c IS NOT NULL 
      AND account_state_manual_admin__c IS NOT NULL 
      AND account_city_manual_admin__c IS NOT NULL 
      AND account_zip_manual_admin__c IS NOT NULL
      AND account_country_manual_admin__c = country_codes.billingcountry
    THEN 'address override'
    WHEN zi_country__c IS NOT NULL 
      AND zi_state_province__c IS NOT NULL 
      AND zi_city__c IS NOT NULL 
      AND zi_zip_postal_code__c IS NOT NULL
      AND zi_country__c = country_codes.billingcountry
    THEN 'zoominfo'
    ELSE 'current address'
  END AS address_source,
  
  -- Country
  CASE 
    WHEN account_country_manual_admin__c IS NOT NULL 
      AND account_state_manual_admin__c IS NOT NULL 
      AND account_city_manual_admin__c IS NOT NULL 
      AND account_zip_manual_admin__c IS NOT NULL
      AND account_country_manual_admin__c = country_codes.billingcountry
    THEN country_codes.billingcountrycode
    WHEN zi_country__c IS NOT NULL 
      AND zi_state_province__c IS NOT NULL 
      AND zi_city__c IS NOT NULL 
      AND zi_zip_postal_code__c IS NOT NULL
      AND zi_country__c = country_codes.billingcountry
    THEN country_codes.billingcountrycode
    ELSE account.billingcountrycode
  END AS child_account_billingcountrycode,
  
  -- State
  CASE 
    WHEN account_country_manual_admin__c IS NOT NULL 
      AND account_state_manual_admin__c IS NOT NULL 
      AND account_city_manual_admin__c IS NOT NULL 
      AND account_zip_manual_admin__c IS NOT NULL
      AND account_state_manual_admin__c = country_codes.billingstate
    THEN country_codes.billingstatecode
    WHEN zi_country__c IS NOT NULL 
      AND zi_state_province__c IS NOT NULL 
      AND zi_city__c IS NOT NULL 
      AND zi_zip_postal_code__c IS NOT NULL
      AND zi_state_province__c = country_codes.billingstate
    THEN country_codes.billingstatecode
    ELSE account.billingstatecode
  END AS child_account_billingstatecode,
  
  -- City
  CASE 
    WHEN account_country_manual_admin__c IS NOT NULL 
      AND account_state_manual_admin__c IS NOT NULL 
      AND account_city_manual_admin__c IS NOT NULL 
      AND account_zip_manual_admin__c IS NOT NULL 
    THEN account_city_manual_admin__c
    WHEN zi_country__c IS NOT NULL 
      AND zi_state_province__c IS NOT NULL 
      AND zi_city__c IS NOT NULL 
      AND zi_zip_postal_code__c IS NOT NULL
      AND zi_country__c = country_codes.billingcountry
    THEN zi_city__c
    ELSE billingcity
  END AS child_account_billingcity,
  
  -- Zip/Postal Code
  CASE 
    WHEN account_country_manual_admin__c IS NOT NULL 
      AND account_state_manual_admin__c IS NOT NULL 
      AND account_city_manual_admin__c IS NOT NULL 
      AND account_zip_manual_admin__c IS NOT NULL 
    THEN account_zip_manual_admin__c
    WHEN zi_country__c IS NOT NULL 
      AND zi_state_province__c IS NOT NULL
      AND zi_city__c IS NOT NULL 
      AND zi_zip_postal_code__c IS NOT NULL
      AND zi_country__c = country_codes.billingcountry
    THEN zi_zip_postal_code__c
    ELSE billingpostalcode
  END AS child_account_billingpostalcode
 
 FROM account
 LEFT JOIN user
    ON account.ownerid = user.id
  LEFT JOIN country_codes
    ON (
      account.billingcountrycode = country_codes.billingcountrycode
      AND (account.billingstatecode = country_codes.billingstatecode OR country_codes.billingstatecode IS NULL)
    )
  WHERE NOT isdeleted
),

-- Get a count of child accounts by industry for each parent
accounts_by_industry AS (
  SELECT
    trachier__primary_master_account__c,
    industry,
    COUNT(id) AS accounts,
    CASE 
      WHEN industry IN ('Internet Software & Services', 'Banking', 'Finance', 'Insurance', 'Technology') THEN 1 
      WHEN industry IN ('Telecommunications', 'Aerospace & Defense', 'Healthcare', 'Pharmaceuticals', 'Automotive', 'Manufacturing') THEN 2
      ELSE 3
    END                                                                                                              AS icp_priority,
    ROW_NUMBER() OVER (
      PARTITION BY trachier__primary_master_account__c
      ORDER BY COUNT(id) DESC, icp_priority ASC, industry ASC 
    )                                                                                                                AS row_number
  FROM account
  GROUP BY
    trachier__primary_master_account__c,
    industry
  ORDER BY
    trachier__primary_master_account__c ASC,
    accounts DESC
),

-- Choose a single industry value for each parent based on which industry 
-- has highest count of child accounts
get_parent_industry AS (
  SELECT
    trachier__primary_master_account__c,
    industry AS parent_industry
  FROM accounts_by_industry
  WHERE row_number = 1
),

atr_base AS (

  SELECT
    dim_crm_account_id,
    SUM(CASE WHEN fiscal_year = '2024' THEN arr END)                                                                 AS fy24_atr,
    SUM(CASE WHEN fiscal_year = '2025' THEN arr END)                                                                 AS fy25_atr,
    SUM(CASE WHEN fiscal_year = '2026' THEN arr END)                                                                 AS fy26_atr,
    SUM(CASE WHEN fiscal_year = '2027' THEN arr END)                                                                 AS fy27_atr,
    SUM(CASE WHEN fiscal_year = 2026 AND fiscal_quarter_name_fy = 'FY26-Q4' THEN arr ELSE 0 END)                     AS fy26_q4_atr,
    COUNT(DISTINCT CASE WHEN fiscal_year = '2025' THEN subscription_name END)                                        AS fy25_sub_atr,
    COUNT(DISTINCT CASE WHEN fiscal_year = '2026' THEN subscription_name END)                                        AS fy26_sub_atr,
    COUNT(DISTINCT CASE WHEN fiscal_year = '2026' AND fiscal_quarter_name_fy = 'FY26-Q4' THEN subscription_name END) AS fy26_q4_sub_atr,
    COUNT(DISTINCT CASE WHEN fiscal_year = '2027' THEN subscription_name END)                                        AS fy27_sub_atr
  FROM fct_available_to_renew
  WHERE arr != 0
  GROUP BY 1

),

atr AS (

  SELECT
    dim_crm_account_id,
    SUM(fy24_atr)                       AS fy24_atr,
    SUM(fy25_atr)                       AS fy25_atr,
    SUM(fy26_atr)                       AS fy26_atr,
    SUM(fy27_atr + fy26_q4_atr)         AS fy27_atr,
    SUM(fy25_sub_atr)                   AS fy25_sub_atr,
    SUM(fy26_sub_atr)                   AS fy26_sub_atr,
    SUM(fy27_sub_atr + fy26_q4_sub_atr) AS fy27_sub_atr
  FROM atr_base
  GROUP BY 1

),

ci_utilization AS (

  SELECT
    dim_crm_account_id,
    account_weighted_ci_utilization                AS ci_utilization,
    account_weighted_license_utilization           AS license_utilization,
    account_weighted_duo_total_license_utilization AS duo_license_utilization
  FROM rpt_product_usage_health_score_account_roll_up
  WHERE reporting_month > DATE('2024-02-01')
    AND reporting_month = DATEADD('month', -1, DATE_TRUNC('month', CURRENT_DATE)) --use data from most recent fully completed month 

),

version_18_2_seat_count_cte_1 AS (

  SELECT
    mart_arr.arr_month,
    mart_arr.dim_crm_account_id,
    mart_arr.crm_account_name,
    mart_arr.dim_subscription_id,
    mart_arr.arr,
    mart_arr.product_tier_name,
    mart_arr.product_delivery_type,
    rpt_product_usage_health_score.license_user_count,
    CASE 
      WHEN mart_arr.is_arpu = TRUE AND mart_arr.is_licensed_user_base_product = TRUE 
      THEN mart_arr.quantity 
    END AS seats,
    CASE 
      WHEN rpt_product_usage_health_score.license_user_count IS NULL 
        AND mart_arr.product_delivery_type != 'SaaS'
      THEN seats  
      ELSE 0  
    END AS unknown_version_seats,
    MAX(rpt_product_usage_health_score.cleaned_version) AS gitlab_version,
    CASE
      WHEN
        (
          LEFT(gitlab_version, 4) = '18.2'
          OR LEFT(gitlab_version, 4) = '18.3'
          OR LEFT(gitlab_version, 4) = '18.4'
          OR LEFT(gitlab_version, 4) = '18.5'
          OR LEFT(gitlab_version, 4) = '18.6'
          OR mart_arr.product_delivery_type = 'SaaS'
        )
        AND mart_arr.product_tier_name LIKE '%Ultimate%'
        THEN rpt_product_usage_health_score.license_user_count
    END                                                 AS "# Ultimate Seats Gitlab 18.2+",
    CASE
      WHEN
        (
          LEFT(gitlab_version, 4) = '18.2'
          OR LEFT(gitlab_version, 4) = '18.3'
          OR LEFT(gitlab_version, 4) = '18.4'
          OR LEFT(gitlab_version, 4) = '18.5'
          OR LEFT(gitlab_version, 4) = '18.6'
          OR mart_arr.product_delivery_type = 'SaaS'
        )
        AND mart_arr.product_tier_name LIKE '%Premium%'
        THEN rpt_product_usage_health_score.license_user_count
    END                                                 AS "# Premium Seats Gitlab 18.2+"
  FROM mart_arr
  LEFT JOIN rpt_product_usage_health_score
    ON mart_arr.dim_subscription_id = rpt_product_usage_health_score.dim_subscription_id
  WHERE arr_month = DATEADD('month', -1, DATE_TRUNC('month', CURRENT_DATE))
    AND snapshot_month = DATEADD('month', -1, DATE_TRUNC(MONTH, CURRENT_DATE)) --use data from most recent fully completed month
    AND instance_type = 'Production' -- use data from production instances only
  -- keeping GROUP BY ALL with gitlab_version calculation and referencing it in the case statements
  GROUP BY ALL

),

version_18_2_seat_count_cte_2 AS (

  SELECT
    dim_crm_account_id,
    SUM("# Ultimate Seats Gitlab 18.2+") AS "Total Ultimate Seats on Gitlab 18.2+",
    SUM("# Premium Seats Gitlab 18.2+")  AS "Total Premium Seats on Gitlab 18.2+",
    SUM(unknown_version_seats)               AS unknown_version_seats
  FROM version_18_2_seat_count_cte_1
  GROUP BY 1

),

duo_arr AS (

  SELECT
    dim_crm_account_id,
    SUM(duo_net_arr) AS duo_arr
  FROM mart_crm_opportunity
  WHERE fpa_master_bookings_flag = TRUE
  GROUP BY 1
  HAVING duo_arr IS NOT NULL

),

open_renewal_opps AS (

  SELECT
    id AS dim_crm_account_id,
    count_of_open_renewal_opportunities__c
  FROM account

),

net_arr_ttm AS (

  SELECT
    dim_crm_account_id,
    SUM(booked_net_arr)                                                                          AS ttm_net_arr,
    SUM(CASE WHEN sales_qualified_source_name != 'Web Direct Generated' THEN net_arr ELSE 0 END) AS ttm_net_arr_non_web
  FROM mart_crm_opportunity
  WHERE close_date BETWEEN DATEADD(MONTH, -12, DATE_TRUNC('month', GETDATE())) AND DATE_TRUNC('month', GETDATE())
    AND fpa_master_bookings_flag = TRUE
  GROUP BY 1

),

net_arr_fiscal AS (

  SELECT
    dim_crm_account_id,
    SUM(CASE WHEN close_fiscal_year = 2023 AND is_eligible_churn_contraction = 0 THEN booked_net_arr ELSE 0 END) AS fy23_gross_arr,
    SUM(CASE WHEN close_fiscal_year = 2024 AND is_eligible_churn_contraction = 0 THEN booked_net_arr ELSE 0 END) AS fy24_gross_arr,
    SUM(CASE WHEN close_fiscal_year = 2025 AND is_eligible_churn_contraction = 0 THEN booked_net_arr ELSE 0 END) AS fy25_gross_arr,
    SUM(CASE WHEN close_fiscal_year = 2026 AND is_eligible_churn_contraction = 0 THEN booked_net_arr ELSE 0 END) AS fy26_gross_arr,

    SUM(CASE WHEN close_fiscal_year = 2023 THEN booked_net_arr ELSE 0 END)                                       AS fy23_net_arr,
    SUM(CASE WHEN close_fiscal_year = 2024 THEN booked_net_arr ELSE 0 END)                                       AS fy24_net_arr,
    SUM(CASE WHEN close_fiscal_year = 2025 THEN booked_net_arr ELSE 0 END)                                       AS fy25_net_arr,
    SUM(CASE WHEN close_fiscal_year = 2026 THEN booked_net_arr ELSE 0 END)                                       AS fy26_net_arr,

    SUM(CASE WHEN close_fiscal_year = 2023 AND is_eligible_churn_contraction = 1 THEN booked_net_arr ELSE 0 END) AS fy23_churn_contraction_arr,
    SUM(CASE WHEN close_fiscal_year = 2024 AND is_eligible_churn_contraction = 1 THEN booked_net_arr ELSE 0 END) AS fy24_churn_contraction_arr,
    SUM(CASE WHEN close_fiscal_year = 2025 AND is_eligible_churn_contraction = 1 THEN booked_net_arr ELSE 0 END) AS fy25_churn_contraction_arr,
    SUM(CASE WHEN close_fiscal_year = 2026 AND is_eligible_churn_contraction = 1 THEN booked_net_arr ELSE 0 END) AS fy26_churn_contraction_arr

    -- SUM(CASE WHEN close_fiscal_year = 2024 AND SALES_QUALIFIED_SOURCE_name != 'Web Direct Generated' THEN net_arr ELSE 0 END) AS FY24_net_arr_non_web,
    -- SUM(CASE WHEN close_fiscal_year = 2025 AND SALES_QUALIFIED_SOURCE_name != 'Web Direct Generated' THEN net_arr ELSE 0 END) AS FY25_net_arr_non_web

  FROM mart_crm_opportunity
  WHERE close_fiscal_year IN ('2023', '2024', '2025', '2026')
    AND fpa_master_bookings_flag = TRUE
    AND net_arr != 0
  GROUP BY 1

),

op AS (  --open pipe

  SELECT
    dim_crm_account_id,
    SUM(CASE WHEN close_fiscal_year = 2025 THEN open_1plus_net_arr ELSE 0 END) AS fy25_op,
    SUM(CASE WHEN close_fiscal_year = 2026 THEN open_1plus_net_arr ELSE 0 END) AS fy26_op,
    SUM(CASE WHEN close_fiscal_year = 2027 THEN open_1plus_net_arr ELSE 0 END) AS fy27_op
  FROM mart_crm_opportunity
  WHERE close_fiscal_year IN ('2025', '2026', '2027')
    AND is_eligible_open_pipeline = TRUE
  GROUP BY 1

),

pg AS ( -- pipe gen based on arr created date

  SELECT
    dim_crm_account_id,
    SUM(CASE WHEN pipeline_created_fiscal_year = 2023 THEN net_arr ELSE 0 END) AS fy23_pg,
    SUM(CASE WHEN pipeline_created_fiscal_year = 2024 THEN net_arr ELSE 0 END) AS fy24_pg,
    SUM(CASE WHEN pipeline_created_fiscal_year = 2025 THEN net_arr ELSE 0 END) AS fy25_pg,
    SUM(CASE WHEN pipeline_created_fiscal_year = 2026 THEN net_arr ELSE 0 END) AS fy26_pg
  FROM mart_crm_opportunity
  WHERE is_net_arr_pipeline_created = TRUE
    AND stage_1_discovery_date IS NOT NULL --using this for opps created before is_net_arr_pipeline_created flag existed
  GROUP BY 1

),

ps_pg AS (   --pipe gen for professional services based on opp created date

  SELECT
    dim_crm_account_id,
    SUM(CASE WHEN created_fiscal_year = 2025 AND proserv_amount IS NOT NULL OR professional_services_value IS NOT NULL THEN COALESCE(proserv_amount, professional_services_value) ELSE 0 END) AS fy25_ps_pg,
    SUM(CASE WHEN created_fiscal_year = 2026 AND proserv_amount IS NOT NULL OR professional_services_value IS NOT NULL THEN COALESCE(proserv_amount, professional_services_value) ELSE 0 END) AS fy26_ps_pg
  FROM mart_crm_opportunity
  WHERE stage_1_discovery_date IS NOT NULL
  GROUP BY 1

),

arr AS (

  SELECT
    dim_crm_account_id,
    SUM(CASE WHEN fiscal_year = 2022 THEN arr END)                                                                                                                                                                   AS fy22_arr,
    SUM(CASE WHEN fiscal_year = 2023 THEN arr END)                                                                                                                                                                   AS fy23_arr,
    SUM(CASE WHEN fiscal_year = 2024 THEN arr END)                                                                                                                                                                   AS fy24_arr,
    SUM(CASE WHEN fiscal_year = 2025 THEN arr END)                                                                                                                                                                   AS fy25_arr,
    SUM(CASE WHEN fiscal_year = 2026 THEN arr END)                                                                                                                                                                   AS fy26_arr,
    SUM(CASE WHEN arr_month = DATE_TRUNC('month', DATEADD('month', -1, CURRENT_DATE())) THEN arr END)                                                                                                                AS cur_arr,

    SUM(CASE WHEN fiscal_year = 2022 AND is_arpu = TRUE AND is_licensed_user_base_product = TRUE THEN quantity END)                                                                                                  AS fy22_seats,
    SUM(CASE WHEN fiscal_year = 2023 AND is_arpu = TRUE AND is_licensed_user_base_product = TRUE THEN quantity END)                                                                                                  AS fy23_seats,
    SUM(CASE WHEN fiscal_year = 2024 AND is_arpu = TRUE AND is_licensed_user_base_product = TRUE THEN quantity END)                                                                                                  AS fy24_seats,
    SUM(CASE WHEN fiscal_year = 2025 AND is_arpu = TRUE AND is_licensed_user_base_product = TRUE THEN quantity END)                                                                                                  AS fy25_seats,
    SUM(CASE WHEN fiscal_year = 2026 AND is_arpu = TRUE AND is_licensed_user_base_product = TRUE THEN quantity END)                                                                                                  AS fy26_seats,
    SUM(CASE WHEN arr_month = DATE_TRUNC('month', DATEADD('month', -1, CURRENT_DATE())) AND is_arpu = TRUE AND is_licensed_user_base_product = TRUE THEN quantity END)                                               AS cur_seats,

    -- for 2YCAGR calc
    SUM(CASE WHEN arr_month = DATE_TRUNC('month', DATEADD(MONTH, -13, CURRENT_DATE())) THEN arr END)                                                                                                                 AS py_cur_arr,
    SUM(CASE WHEN arr_month = DATE_TRUNC('month', DATEADD(MONTH, -25, CURRENT_DATE())) THEN arr END)                                                                                                                 AS py2_cur_arr,

    SUM(CASE WHEN LOWER(product_tier_name) LIKE '%ultimate%' AND arr_month = DATE_TRUNC('month', DATEADD('month', -1, CURRENT_DATE())) THEN arr END)                                                                 AS cur_ultimate_arr,
    SUM(CASE WHEN LOWER(product_tier_name) LIKE '%premium%' AND arr_month = DATE_TRUNC('month', DATEADD('month', -1, CURRENT_DATE())) THEN arr END)                                                                  AS cur_premium_arr,
    SUM(CASE WHEN LOWER(product_tier_name) LIKE '%ultimate' AND arr_month = DATE_TRUNC('month', DATEADD('month', -1, CURRENT_DATE())) AND is_arpu = TRUE AND is_licensed_user_base_product = TRUE THEN quantity END) AS cur_ultimate_seats,
    SUM(CASE WHEN LOWER(product_tier_name) LIKE '%premium%' AND arr_month = DATE_TRUNC('month', DATEADD('month', -1, CURRENT_DATE())) AND is_arpu = TRUE AND is_licensed_user_base_product = TRUE THEN quantity END) AS cur_premium_seats,
    SUM(CASE WHEN LOWER(product_tier_name) LIKE '%dedicated%' AND arr_month = DATE_TRUNC('month', DATEADD('month', -1, CURRENT_DATE())) THEN arr END)                                                                AS cur_dedicated_arr

  FROM mart_arr
  GROUP BY 1

),

combined_historic_scores AS (

  SELECT
    COALESCE(prep_ptpt_scores_by_user.dim_marketing_contact_id, prep_ptpf_scores_by_user.dim_marketing_contact_id, prep_ptpt_scores_by_user.dim_marketing_contact_id)                                  AS dim_marketing_contact_id_combined,
    COALESCE(prep_ptpt_scores_by_user.score_date, prep_ptpf_scores_by_user.score_date, prep_ptpl_scores_by_user.score_date)                                                                            AS score_date_combined,

    /*
    -- Logic is as follows:
    - Trials: Because trials are updated daily, we can use the daily score when determining which model (ptpt, ptpf, ptpl) to use. Once the trial is over, their score will revert to NULL for their trial score
    - Free: Updated monthly. Therefore we will want to pull use the most recent Free score on or before the selected date when determining which model (ptpt, ptpf, ptpl) to use. This is why we are using the LAG function with IGNORE NULLS
    - Leads: Same logic as free
    - Once the historic ptpt, ptpf, and ptpl scores for each date are determined, then the logic is applied to determine which score actually gets populated in Salesforce
    */

    prep_ptpt_scores_by_user.score_group                                                                                                                                                               AS latest_ptpt,
    COALESCE(prep_ptpf_scores_by_user.score_group, LAG(prep_ptpf_scores_by_user.score_group, 1, NULL) IGNORE NULLS OVER (PARTITION BY dim_marketing_contact_id_combined ORDER BY score_date_combined)) AS latest_ptpf,
    COALESCE(prep_ptpl_scores_by_user.score_group, LAG(prep_ptpl_scores_by_user.score_group, 1, NULL) IGNORE NULLS OVER (PARTITION BY dim_marketing_contact_id_combined ORDER BY score_date_combined)) AS latest_ptpl,
    prep_ptpf_scores_by_user.score_group                                                                                                                                                               AS ptpf_score_group,
    prep_ptpl_scores_by_user.score_group                                                                                                                                                               AS ptpl_score_group,
    COALESCE(prep_ptpt_scores_by_user.score_date, LAG(prep_ptpt_scores_by_user.score_date, 1, NULL) IGNORE NULLS OVER (PARTITION BY dim_marketing_contact_id_combined ORDER BY score_date_combined))   AS latest_ptpt_score_date,
    COALESCE(prep_ptpf_scores_by_user.score_date, LAG(prep_ptpf_scores_by_user.score_date, 1, NULL) IGNORE NULLS OVER (PARTITION BY dim_marketing_contact_id_combined ORDER BY score_date_combined))   AS latest_ptpf_score_date,
    COALESCE(prep_ptpl_scores_by_user.score_date, LAG(prep_ptpl_scores_by_user.score_date, 1, NULL) IGNORE NULLS OVER (PARTITION BY dim_marketing_contact_id_combined ORDER BY score_date_combined))   AS latest_ptpl_score_date,

    --Create Logic for which score source to use
    CASE
      WHEN latest_ptpt >= 4 AND DATEDIFF('DAY', latest_ptpt_score_date, score_date_combined) <= 5  -- Only use if score has been updated in last 5 days
        THEN 'Trial'
      WHEN latest_ptpf = 5 AND DATEDIFF('DAY', latest_ptpf_score_date, score_date_combined) <= 45 -- Only use if score has been updated in last 45 days
        THEN 'Free'
      WHEN latest_ptpl = 5 AND DATEDIFF('DAY', latest_ptpl_score_date, score_date_combined) <= 45 -- Only use if score has been updated in last 45 days
        THEN 'Lead'
      WHEN latest_ptpf >= 4 AND DATEDIFF('DAY', latest_ptpf_score_date, score_date_combined) <= 45 -- Only use if score has been updated in last 45 days
        THEN 'Free'
      WHEN latest_ptpl >= 4 AND DATEDIFF('DAY', latest_ptpl_score_date, score_date_combined) <= 45 -- Only use if score has been updated in last 45 days
        THEN 'Lead'
      WHEN prep_ptpt_scores_by_user.dim_marketing_contact_id IS NOT NULL
        THEN 'Trial'
      WHEN prep_ptpf_scores_by_user.dim_marketing_contact_id IS NOT NULL
        THEN 'Free'
      ELSE 'Lead'
    END                                                                                                                                                                                                AS ptp_source,

    --Create logic for pulling in the appropriate score
    CASE
      WHEN ptp_source = 'Trial'
        THEN latest_ptpt
      WHEN ptp_source = 'Free'
        THEN latest_ptpf
      WHEN ptp_source = 'Lead'
        THEN latest_ptpl
    END                                                                                                                                                                                                AS score_group,

    CASE
      WHEN ptp_source = 'Trial'
        THEN latest_ptpt_score_date
      WHEN ptp_source = 'Free'
        THEN latest_ptpf_score_date
      WHEN ptp_source = 'Lead'
        THEN latest_ptpl_score_date
    END                                                                                                                                                                                                AS last_score_date

  FROM prep_ptpt_scores_by_user
  FULL JOIN prep_ptpf_scores_by_user
    ON prep_ptpt_scores_by_user.dim_marketing_contact_id = prep_ptpf_scores_by_user.dim_marketing_contact_id
      AND prep_ptpt_scores_by_user.score_date = prep_ptpf_scores_by_user.score_date
  FULL JOIN prep_ptpl_scores_by_user
    ON prep_ptpt_scores_by_user.dim_marketing_contact_id = prep_ptpl_scores_by_user.dim_marketing_contact_id
      AND prep_ptpt_scores_by_user.score_date = prep_ptpl_scores_by_user.score_date
  ORDER BY dim_marketing_contact_id_combined, score_date_combined

),

combined_historic_scores_lag AS (

  SELECT
    *,
    --Determine when a score changes based on previous score
    LAG(score_group, 1, NULL) IGNORE NULLS OVER (PARTITION BY dim_marketing_contact_id_combined ORDER BY score_date_combined)            AS prev_group,
    --Determine the next time the model was scored so we know when a score is valid until
    LAG(score_date_combined, -1, NULL) IGNORE NULLS OVER (PARTITION BY dim_marketing_contact_id_combined ORDER BY score_date_combined)   AS next_score_date,
    --Group scores for a marketing ID together if they dont change. Once the score changes then a new "rank" is created
    CONDITIONAL_TRUE_EVENT(score_group != prev_group) OVER (PARTITION BY dim_marketing_contact_id_combined ORDER BY score_date_combined) AS score_group_rank
  FROM combined_historic_scores

),

score_date AS (

  SELECT
    dim_marketing_contact_id_combined AS dim_marketing_contact_id,
    score_group,
    ptp_source,
    score_date_combined               AS score_date
  FROM combined_historic_scores_lag

),

max_ptp_score AS (

  SELECT
    dim_crm_account_id,
    MAX(CASE WHEN score_date.ptp_source = 'Trial' THEN score_date.score_group END) AS max_trial_ptp_score,
    MAX(CASE WHEN score_date.ptp_source = 'Free' THEN score_date.score_group END)  AS max_free_ptp_score
  FROM score_date
  LEFT JOIN mart_marketing_contact_no_pii
    ON score_date.dim_marketing_contact_id = mart_marketing_contact_no_pii.dim_marketing_contact_id
  LEFT JOIN account
    ON mart_marketing_contact_no_pii.dim_crm_account_id = account.id
  GROUP BY 1

),

saas_seats AS (
  SELECT
    dim_crm_account_id,
    SUM(CASE 
      WHEN LOWER(product_tier_name) LIKE '%saas%' 
        AND is_arpu = TRUE 
        AND is_licensed_user_base_product = TRUE
        AND arr_month = DATE_TRUNC('month', DATEADD('month', -1, CURRENT_DATE))
      THEN quantity 
    END) AS cur_saas_seats
  FROM mart_arr
  GROUP BY 1

),

icp_f500_data AS (
  SELECT
    crm_account_id,
    f500,
    successful_profile
  FROM prod.boneyard.icp_f500_accounts

),

base_with_regions AS (

  SELECT
    --new hierarchy ids
    raw.trachier__hierarchy_id__c,
    raw.trachier__primary_master_account__c,

    --new FY27 parent account id and name
    global_ultimate_parent_account_id,
    global_ultimate_parent_account_name,
    parent_revenue,

    child_account_id                                                                                                                                                   AS dim_crm_account_id,
    child_account_name                                                                                                                                                 AS crm_account_name,

    --where is child account carved currently
    user.user_geo__c                                                                                                                                                   AS crm_account_owner_geo,
    user.user_region__c                                                                                                                                                AS crm_account_owner_region,
    user.user_area__c                                                                                                                                                  AS crm_account_owner_area,
    user.user_segment__c                                                                                                                                               AS crm_account_owner_user_segment,
    current_global_account_owner_name,
    current_child_account_owner_name,

    --pubsec type
    COALESCE(a.pubsec_type, 'Non-PubSec')                                                                                                                              AS pubsec_type,

    dnb.sic_code                                                                                                                                                       AS sic_code,
    CASE 
      WHEN dnb.sic_code IN ('6211', '6221', '6231', '6282', '6289', '6371', '6733', '6722', '6726', '6799') THEN 1 
      ELSE 0 
    END                                                                                                                                                                AS is_pe_investment_sic,

    --industry values
    COALESCE(parent_industry, a.crm_account_industry)                                                                                                                  AS parent_industry,
    CASE
      WHEN parent_industry IN ('Banking', 'Finance', 'Insurance') THEN 'FinServ'
      WHEN parent_industry IN ('Healthcare', 'Pharmaceuticals') THEN 'HLS'
      WHEN parent_industry IN ('Media') THEN 'Media'
      WHEN parent_industry IN ('Automotive') THEN 'Automotive'-- removed agriculture
      WHEN parent_industry IN ('Chemicals', 'Construction', 'Energy', 'Engineering', 'Machinery', 'Manufacturing') THEN 'MFG'-- removed agriculture
      WHEN parent_industry IN ('Shipping', 'Transportation') THEN 'Logistics'
      WHEN parent_industry IN ('Business Services', 'Consulting') THEN 'ProServ'
      WHEN parent_industry IN ('Aerospace & Defense') THEN 'Aerospace & Defense'
      WHEN parent_industry IN ('Education', 'Government', 'Utilities') THEN 'Public Services'
      WHEN parent_industry IN ('Apparel', 'Entertainment', 'Food & Beverage', 'Hospitality', 'Retail') THEN 'Retail'
      WHEN parent_industry IN ('Electronics', 'Internet Software & Services', 'Technology') THEN 'TECH'
      WHEN parent_industry IN ('NON PROFIT', 'Not For Profit') THEN 'NON PROFIT'
      WHEN parent_industry IN ('Telecommunications') THEN 'Telcom'
      WHEN parent_industry IN ('Agriculture') THEN 'Agriculture'
      ELSE 'Other'
    END                                                                                                                                                                AS industry_group,
    CASE WHEN (parent_industry IN ('Internet Software & Services', 'Banking', 'Finance', 'Insurance', 'Technology') OR a.pubsec_type IN ('ROW-PubSec', 'US-PubSec')) THEN 1 ELSE 0 END AS target_industry,
    CASE WHEN parent_industry IN ('Telecommunications', 'Aerospace & Defense', 'Healthcare', 'Pharmaceuticals', 'Automotive', 'Manufacturing') THEN 1 ELSE 0 END AS expanded_industry_only,

    --ptp values
    COALESCE(max_trial_ptp_score, 1)                                                                                                                                   AS max_trial_ptp_score,
    COALESCE(max_free_ptp_score, 1)                                                                                                                                    AS max_free_ptp_score,
    CASE WHEN max_trial_ptp_score >= 4 OR max_free_ptp_score >= 4 THEN 1 ELSE 0 END                                                                                    AS high_ptp,

    --new FY27 parent address
    global_ultimate_billingcountrycode,
    global_ultimate_billingstatecode,
    global_ultimate_billingcity,
    global_ultimate_billingpostalcode,

    CASE
      WHEN global_ultimate_billingcountrycode IN ('AD', 'AE', 'AF', 'AL', 'AM', 'AO', 'AT', 'AX', 'AZ', 'BA', 'BE', 'BF', 'BG', 'BH', 'BI', 'BJ', 'BV', 'BW', 'BY', 'CD', 'CF', 'CG', 'CH', 'CI', 'CM', 'CV', 'CY', 'CZ', 'DE', 'DJ', 'DK', 'DZ', 'EE', 'EG', 'EH', 'ER', 'ES', 'ET', 'FI', 'FO', 'FR', 'GA', 'GB', 'GE', 'GG', 'GH', 'GI', 'GL', 'GM', 'GN', 'GQ', 'GR', 'GW', 'HR', 'HU', 'IE', 'IL', 'IM', 'IQ', 'IR', 'IS', 'IT', 'JE', 'JO', 'KE', 'KG', 'KM', 'KW', 'KZ', 'LB', 'LI', 'LR', 'LS', 'LT', 'LU', 'LV', 'LY', 'MA', 'MC', 'MD', 'ME', 'MG', 'MK', 'ML', 'MR', 'MT', 'MU', 'MW', 'MZ', 'NA', 'NE', 'NG', 'NL', 'NO', 'OM', 'PK', 'PL', 'PS', 'PT', 'QA', 'RE', 'RO', 'RS', 'RU', 'RW', 'SA', 'SC', 'SD', 'SE', 'SH', 'SI', 'SJ', 'SK', 'SL', 'SM', 'SN', 'SO', 'SS', 'ST', 'SY', 'SZ', 'TD', 'TG', 'TJ', 'TM', 'TN', 'TR', 'TZ', 'UA', 'UG', 'UZ', 'VA', 'YE', 'YT', 'ZA', 'ZM', 'ZW') THEN 'EMEA'
      WHEN global_ultimate_billingcountrycode IN ('AQ', 'AU', 'BD', 'BN', 'BT', 'CC', 'CK', 'CX', 'FJ', 'HM', 'ID', 'IN', 'IO', 'JP', 'KH', 'KI', 'KP', 'KR', 'LA', 'LK', 'MH', 'MM', 'MN', 'MV', 'MY', 'NC', 'NF', 'NP', 'NR', 'NU', 'NZ', 'PF', 'PG', 'PH', 'PN', 'SB', 'SG', 'TF', 'TH', 'TK', 'TL', 'TO', 'TV', 'TW', 'VN', 'VU', 'WS') THEN 'APJ'
      WHEN global_ultimate_billingcountrycode IN ('AG', 'AI', 'AR', 'AW', 'BB', 'BL', 'BM', 'BO', 'BQ', 'BR', 'BS', 'BZ', 'CA', 'CL', 'CO', 'CR', 'CU', 'CW', 'DM', 'DO', 'EC', 'FK', 'GD', 'GF', 'GP', 'GS', 'GT', 'GY', 'HN', 'HT', 'JM', 'KN', 'KY', 'LC', 'MF', 'MQ', 'MS', 'MX', 'NI', 'PA', 'PE', 'PM', 'PY', 'SR', 'SV', 'SX', 'TC', 'TT', 'US', 'UY', 'VC', 'VE', 'VG', 'WF') THEN 'AMER'
      WHEN global_ultimate_billingcountrycode IN ('CN', 'HK', 'MO') THEN 'JIHU'
    END                                                                                                                                                                AS global_geo,

    --child account address
    child_account_billingcountrycode,
    child_account_billingstatecode,
    child_account_billingcity,
    child_account_billingpostalcode,

    CASE
      WHEN child_account_billingcountrycode IN ('AD', 'AE', 'AF', 'AL', 'AM', 'AO', 'AT', 'AX', 'AZ', 'BA', 'BE', 'BF', 'BG', 'BH', 'BI', 'BJ', 'BV', 'BW', 'BY', 'CD', 'CF', 'CG', 'CH', 'CI', 'CM', 'CV', 'CY', 'CZ', 'DE', 'DJ', 'DK', 'DZ', 'EE', 'EG', 'EH', 'ER', 'ES', 'ET', 'FI', 'FO', 'FR', 'GA', 'GB', 'GE', 'GG', 'GH', 'GI', 'GL', 'GM', 'GN', 'GQ', 'GR', 'GW', 'HR', 'HU', 'IE', 'IL', 'IM', 'IQ', 'IR', 'IS', 'IT', 'JE', 'JO', 'KE', 'KG', 'KM', 'KW', 'KZ', 'LB', 'LI', 'LR', 'LS', 'LT', 'LU', 'LV', 'LY', 'MA', 'MC', 'MD', 'ME', 'MG', 'MK', 'ML', 'MR', 'MT', 'MU', 'MW', 'MZ', 'NA', 'NE', 'NG', 'NL', 'NO', 'OM', 'PK', 'PL', 'PS', 'PT', 'QA', 'RE', 'RO', 'RS', 'RU', 'RW', 'SA', 'SC', 'SD', 'SE', 'SH', 'SI', 'SJ', 'SK', 'SL', 'SM', 'SN', 'SO', 'SS', 'ST', 'SY', 'SZ', 'TD', 'TG', 'TJ', 'TM', 'TN', 'TR', 'TZ', 'UA', 'UG', 'UZ', 'VA', 'YE', 'YT', 'ZA', 'ZM', 'ZW') THEN 'EMEA'
      WHEN child_account_billingcountrycode IN ('AQ', 'AU', 'BD', 'BN', 'BT', 'CC', 'CK', 'CX', 'FJ', 'HM', 'ID', 'IN', 'IO', 'JP', 'KH', 'KI', 'KP', 'KR', 'LA', 'LK', 'MH', 'MM', 'MN', 'MV', 'MY', 'NC', 'NF', 'NP', 'NR', 'NU', 'NZ', 'PF', 'PG', 'PH', 'PN', 'SB', 'SG', 'TF', 'TH', 'TK', 'TL', 'TO', 'TV', 'TW', 'VN', 'VU', 'WS') THEN 'APJ'
      WHEN child_account_billingcountrycode IN ('AG', 'AI', 'AR', 'AW', 'BB', 'BL', 'BM', 'BO', 'BQ', 'BR', 'BS', 'BZ', 'CA', 'CL', 'CO', 'CR', 'CU', 'CW', 'DM', 'DO', 'EC', 'FK', 'GD', 'GF', 'GP', 'GS', 'GT', 'GY', 'HN', 'HT', 'JM', 'KN', 'KY', 'LC', 'MF', 'MQ', 'MS', 'MX', 'NI', 'PA', 'PE', 'PM', 'PY', 'SR', 'SV', 'SX', 'TC', 'TT', 'US', 'UY', 'VC', 'VE', 'VG', 'WF') THEN 'AMER'
      WHEN child_account_billingcountrycode IN ('CN', 'HK', 'MO') THEN 'JIHU'
    END                                                                                                                                                                AS du_geo,

    
    CASE
      WHEN global_ultimate_billingcountrycode IN ('AU', 'CK', 'CX', 'FJ', 'HM', 'IO', 'KI', 'MH', 'NC', 'NF', 'NR', 'NU', 'PF', 'PG', 'PN', 'SB', 'TK', 'TL', 'TO', 'TV', 'VU', 'WS', 'NZ') THEN 'ANZ'
      WHEN global_ultimate_billingcountrycode IN ('AQ', 'BN', 'CC', 'ID', 'KH', 'KP', 'KR', 'LA', 'MM', 'MN', 'MY', 'PH', 'SG', 'TF', 'TH', 'TW', 'VN') THEN 'ASIA'
      WHEN global_ultimate_billingcountrycode IN ('CZ', 'HU', 'PL', 'RO', 'SK', 'AM', 'AZ', 'GE', 'KG', 'KZ', 'MD', 'TJ', 'UA', 'UZ', 'LT', 'LV', 'EE') THEN 'EGC'
      WHEN global_ultimate_billingcountrycode IN ('DZ', 'EH', 'MA', 'TN', 'AL', 'BA', 'CY', 'GR', 'HR', 'ME', 'MK', 'MT', 'RS', 'SI', 'BG', 'IL', 'TR') THEN 'MED'
      WHEN global_ultimate_billingcountrycode = 'CA' THEN 'CAN'
      WHEN global_ultimate_billingcountrycode IN ('FR', 'MC', 'RE', 'AD', 'ES', 'PT', 'IT', 'SM', 'VA') THEN 'SEUR'
      WHEN global_ultimate_billingcountrycode IN ('AT', 'CH', 'DE', 'LI') THEN 'DACH'
      WHEN global_ultimate_billingcountrycode IN ('BR', 'AG', 'AI', 'AR', 'AW', 'BB', 'BL', 'BM', 'BO', 'BQ', 'BS', 'BZ', 'CL', 'CO', 'CR', 'CU', 'CW', 'DM', 'DO', 'EC', 'FK', 'GD', 'GF', 'GP', 'GS', 'GT', 'GY', 'HN', 'HT', 'JM', 'KN', 'KY', 'LC', 'MF', 'MQ', 'MS', 'MX', 'NI', 'PA', 'PE', 'PM', 'PY', 'SR', 'SV', 'SX', 'TC', 'TT', 'UY', 'VC', 'VE', 'VG', 'WF') THEN 'LATAM'
      WHEN global_ultimate_billingcountrycode IN ('BD', 'BT', 'IN', 'LK', 'MV', 'NP') THEN 'IN'
      WHEN global_ultimate_billingcountrycode = 'JP' THEN 'JAPAN'
      WHEN global_ultimate_billingcountrycode IN ('AO', 'BF', 'BI', 'BJ', 'BW', 'CD', 'CF', 'CG', 'CI', 'CM', 'CV', 'DJ', 'EG', 'ER', 'ET', 'GA', 'GH', 'GM', 'GN', 'GQ', 'GW', 'KE', 'KM', 'LR', 'LS', 'LY', 'MG', 'ML', 'MR', 'MW', 'SC', 'SD', 'SL', 'SN', 'SO', 'SS', 'SY', 'SZ', 'TD', 'TG', 'TZ', 'UG', 'YE', 'ZA', 'ZM', 'ZW', 'MU', 'MZ', 'NA', 'NE', 'NG', 'RW', 'SH', 'ST', 'YT', 'SA', 'AE', 'AF', 'BH', 'IQ', 'IR', 'JO', 'KW', 'LB', 'OM', 'PK', 'PS', 'QA', 'TM') THEN 'META'
      WHEN global_ultimate_billingcountrycode IN ('BE', 'LU', 'NL', 'AX', 'BV', 'DK', 'FI', 'FO', 'GL', 'IS', 'NO', 'SE', 'SJ', 'GB', 'GG', 'GI', 'IE', 'IM', 'JE') THEN 'NEUR'
      WHEN global_ultimate_billingcountrycode IN ('BY', 'RU') THEN 'RUS'
      WHEN global_ultimate_billingcountrycode IN ('CN', 'HK', 'MO') THEN 'JIHU'
      WHEN global_ultimate_billingcountrycode = 'US' THEN 'AMER'
    END                                                                                                                                                                AS global_region,

    CASE
      WHEN child_account_billingcountrycode IN ('AU', 'CK', 'CX', 'FJ', 'HM', 'IO', 'KI', 'MH', 'NC', 'NF', 'NR', 'NU', 'PF', 'PG', 'PN', 'SB', 'TK', 'TL', 'TO', 'TV', 'VU', 'WS', 'NZ') THEN 'ANZ'
      WHEN child_account_billingcountrycode IN ('AQ', 'BN', 'CC', 'ID', 'KH', 'KP', 'KR', 'LA', 'MM', 'MN', 'MY', 'PH', 'SG', 'TF', 'TH', 'TW', 'VN') THEN 'ASIA'
      WHEN child_account_billingcountrycode IN ('CZ', 'HU', 'PL', 'RO', 'SK','AM', 'AZ', 'GE', 'KG', 'KZ', 'MD', 'TJ', 'UA', 'UZ','LT', 'LV', 'EE') THEN 'EGC'
      WHEN child_account_billingcountrycode IN ('DZ', 'EH', 'MA', 'TN','AL', 'BA', 'CY', 'GR', 'HR', 'ME', 'MK', 'MT', 'RS', 'SI', 'BG', 'IL','TR') THEN 'MED'
      WHEN child_account_billingcountrycode = 'CA' THEN 'CAN'
      WHEN child_account_billingcountrycode IN ('FR', 'MC', 'RE', 'AD', 'ES', 'PT', 'IT', 'SM', 'VA') THEN 'SEUR'
      WHEN child_account_billingcountrycode IN ('AT', 'CH', 'DE', 'LI') THEN 'DACH'
      WHEN child_account_billingcountrycode IN ('BR', 'AG', 'AI', 'AR', 'AW', 'BB', 'BL', 'BM', 'BO', 'BQ', 'BS', 'BZ', 'CL', 'CO', 'CR', 'CU', 'CW', 'DM', 'DO', 'EC', 'FK', 'GD', 'GF', 'GP', 'GS', 'GT', 'GY', 'HN', 'HT', 'JM', 'KN', 'KY', 'LC', 'MF', 'MQ', 'MS', 'MX', 'NI', 'PA', 'PE', 'PM', 'PY', 'SR', 'SV', 'SX', 'TC', 'TT', 'UY', 'VC', 'VE', 'VG', 'WF') THEN 'LATAM'
      WHEN child_account_billingcountrycode IN ('BD', 'BT', 'IN', 'LK', 'MV', 'NP') THEN 'IN'
      WHEN child_account_billingcountrycode = 'JP' THEN 'JAPAN'
      WHEN child_account_billingcountrycode IN ( 'AO', 'BF', 'BI', 'BJ', 'BW', 'CD', 'CF', 'CG', 'CI', 'CM', 'CV', 'DJ', 'EG', 'ER', 'ET', 'GA', 'GH', 'GM', 'GN', 'GQ', 'GW', 'KE', 'KM', 'LR', 'LS', 'LY', 'MG', 'ML', 'MR', 'MW', 'SC', 'SD', 'SL', 'SN', 'SO', 'SS', 'SY', 'SZ', 'TD', 'TG', 'TZ', 'UG', 'YE', 'ZA', 'ZM', 'ZW', 'MU', 'MZ', 'NA', 'NE', 'NG', 'RW', 'SH', 'ST', 'YT', 'SA', 'AE', 'AF', 'BH', 'IQ', 'IR', 'JO', 'KW', 'LB', 'OM', 'PK', 'PS', 'QA', 'TM') THEN 'META'
      WHEN child_account_billingcountrycode IN ('BE', 'LU', 'NL', 'AX', 'BV', 'DK', 'FI', 'FO', 'GL', 'IS', 'NO', 'SE', 'SJ', 'GB', 'GG', 'GI', 'IE', 'IM', 'JE') THEN 'NEUR'
      WHEN child_account_billingcountrycode IN ('BY', 'RU') THEN 'RUS'
      WHEN child_account_billingcountrycode IN ('CN', 'HK', 'MO') THEN 'JIHU'
      WHEN child_account_billingcountrycode = 'US' THEN 'AMER'
    END                                                                                                                                                                AS du_region,

    raw.Account_Demographics_Employee_Count__c                                                                                                                         AS child_account_employee_count,

    MAX(COALESCE(icp.f500, 0))                                                                                                                                         AS f500,
    MAX(COALESCE(icp.successful_profile, 0))                                                                                                                           AS successful_profile,

    MAX(COALESCE(a.pte_score, 1))                                                                                                                                      AS max_pte_score,
    MIN(COALESCE(a.ptc_score, 1))                                                                                                                                      AS min_ptc_score

  FROM mart_crm_account AS a
  LEFT JOIN account AS raw
    ON a.dim_crm_account_id = raw.account_id_18__c
  LEFT JOIN user
    ON raw.ownerid = user.id
  LEFT JOIN dnb
    ON raw.duns__c = dnb.duns_number
  LEFT JOIN global_ultimate_account
    ON raw.trachier__primary_master_account__c = global_ultimate_account.trachier__primary_master_account__c
  LEFT JOIN child_account
    ON raw.id = child_account.child_account_id
  LEFT JOIN get_parent_industry
    ON raw.trachier__primary_master_account__c = get_parent_industry.trachier__primary_master_account__c
  LEFT JOIN max_ptp_score
    ON a.dim_crm_account_id = max_ptp_score.dim_crm_account_id
  LEFT JOIN icp_f500_data AS icp
    ON a.dim_crm_account_id = icp.crm_account_id
  WHERE raw.isdeleted = FALSE --exclude deleted accounts
    AND raw.do_not_do_business__c = FALSE --exclude embargoed accounts
    AND raw.disqualified_accounts__c = FALSE --exclude out of business accounts
    AND raw.recordtypeid = '01261000000it9oAAA' --exclude partner accounts
  {{ dbt_utils.group_by(n=36) }}

),

base AS (
  SELECT
    *,
    MAX(child_account_employee_count) OVER (PARTITION BY global_ultimate_parent_account_id)                                                                            AS global_max_emp_count,
    CASE WHEN global_geo != du_geo THEN 1 ELSE 0 END                                                                                                                   AS domestic_split_hierarchy,
    CASE WHEN (global_geo != du_geo) OR (global_region != du_region) THEN child_account_billingcountrycode ELSE global_ultimate_billingcountrycode END                 AS final_country,
    CASE WHEN (global_geo != du_geo) OR (global_region != du_region) THEN child_account_billingstatecode ELSE global_ultimate_billingstatecode END                     AS final_state,
    CASE WHEN (global_geo != du_geo) OR (global_region != du_region) THEN child_account_billingcity ELSE global_ultimate_billingcity END                               AS final_city,
    CASE WHEN (global_geo != du_geo) OR (global_region != du_region) THEN child_account_billingpostalcode ELSE global_ultimate_billingpostalcode END                   AS final_postalcode,
    CASE WHEN (global_geo != du_geo) OR (global_geo IS NULL) OR (global_region != du_region) THEN du_geo ELSE global_geo END                                           AS final_geo,
    CASE WHEN (global_geo != du_geo) OR (global_region IS NULL) OR (global_region != du_region) THEN du_region ELSE global_region END                                  AS final_region,

    CASE
      WHEN pubsec_type = 'US-PubSec' THEN 'PUBSEC'
      WHEN child_account_billingcountrycode = 'US' AND parent_industry IN ('Banking', 'Finance', 'Insurance') THEN 'FINS'
      ELSE NULL
    END                                                                                                                                                                AS vertical
  
  FROM base_with_regions

),

base_with_segment AS (
  SELECT
    base.*,
    CASE
      WHEN global_geo = 'JIHU' THEN 'JIHU'
      WHEN pubsec_type IN ('US-PubSec') THEN 'PubSec'

      WHEN pubsec_type = 'ROW-PubSec' THEN
        CASE
          WHEN child_account_billingcountrycode IN ('AO', 'BF', 'BI', 'BJ', 'BW', 'CD', 'CF', 'CG', 'CI', 'CM', 'CV', 'DJ', 'EG', 'ER', 'ET', 'GA', 'GH', 'GM', 'GN', 'GQ', 'GW', 'KE', 'KM', 'LR', 'LS', 'LY', 'MG', 'ML', 'MR', 'MW', 'SC', 'SD', 'SL', 'SN', 'SO', 'SS', 'SY', 'SZ', 'TD', 'TG', 'TZ', 'UG', 'YE', 'ZA', 'ZM', 'ZW', 'AL', 'BA', 'CY', 'GR', 'HR', 'ME', 'MK', 'MT', 'RS', 'SI', 'BE', 'LU', 'BG', 'CZ', 'HU', 'PL', 'RO', 'SK', 'AM', 'AZ', 'GE', 'KG', 'KZ', 'MD', 'TJ', 'UA', 'UZ', 'AD', 'ES', 'PT', 'IL', 'IT', 'SM', 'VA', 'SA', 'DZ', 'EH', 'MA', 'TN', 'MU', 'MZ', 'NA', 'NE', 'NG', 'RW', 'SH', 'ST', 'YT', 'AE', 'AF', 'BH', 'IQ', 'IR', 'JO', 'KW', 'LB', 'OM', 'PK', 'PS', 'QA', 'TM', 'LT', 'LV', 'EE', 'BY', 'RU', 'TR') AND global_max_emp_count > 2000 THEN 'Large'
          WHEN global_max_emp_count > 4000 THEN 'Large'
          ELSE 'Mid-Market'  
        END

      WHEN child_account_billingcountrycode IN ('AO', 'BF', 'BI', 'BJ', 'BW', 'CD', 'CF', 'CG', 'CI', 'CM', 'CV', 'DJ', 'EG', 'ER', 'ET', 'GA', 'GH', 'GM', 'GN', 'GQ', 'GW', 'KE', 'KM', 'LR', 'LS', 'LY', 'MG', 'ML', 'MR', 'MW', 'SC', 'SD', 'SL', 'SN', 'SO', 'SS', 'SY', 'SZ', 'TD', 'TG', 'TZ', 'UG', 'YE', 'ZA', 'ZM', 'ZW', 'AL', 'BA', 'CY', 'GR', 'HR', 'ME', 'MK', 'MT', 'RS', 'SI', 'BE', 'LU', 'BG', 'CZ', 'HU', 'PL', 'RO', 'SK', 'AM', 'AZ', 'GE', 'KG', 'KZ', 'MD', 'TJ', 'UA', 'UZ', 'AD', 'ES', 'PT', 'IL', 'IT', 'SM', 'VA', 'SA', 'DZ', 'EH', 'MA', 'TN', 'MU', 'MZ', 'NA', 'NE', 'NG', 'RW', 'SH', 'ST', 'YT', 'AE', 'AF', 'BH', 'IQ', 'IR', 'JO', 'KW', 'LB', 'OM', 'PK', 'PS', 'QA', 'TM', 'LT', 'LV', 'EE', 'BY', 'RU', 'TR') AND global_max_emp_count > 2000 THEN 'Large'
      WHEN global_max_emp_count > 4000 THEN 'Large'
      WHEN ((global_geo = 'APJ' AND global_max_emp_count > 100) OR (global_geo != 'APJ' AND global_max_emp_count > 250) OR du_region IN ('JAPAN', 'LATAM') OR cur_arr > 30000) THEN 'Mid-Market'
      ELSE 'SMB'
    END AS carving_segment
  FROM base
  LEFT JOIN arr
    ON base.dim_crm_account_id = arr.dim_crm_account_id

),

base_with_area AS (

  SELECT
    base_with_segment.*,
    CASE
      WHEN base_with_segment.carving_segment = 'SMB' THEN 'SMB'
      WHEN base_with_segment.final_geo IS NULL THEN 'UNKNOWN'
      WHEN base_with_segment.pubsec_type = 'US-PubSec' THEN 'AMER'
      ELSE base_with_segment.final_geo
    END AS carving_geo,
    CASE 
      WHEN base_with_segment.carving_segment = 'SMB' AND base_with_segment.final_geo = 'AMER' THEN 'AMER'
      WHEN base_with_segment.carving_segment = 'SMB' AND base_with_segment.final_geo = 'APJ' THEN 'APJ'
      WHEN base_with_segment.carving_segment = 'SMB' AND base_with_segment.final_geo = 'EMEA' THEN 'EMEA'
      WHEN base_with_segment.final_country IN ('AX', 'BV', 'DK', 'FO', 'FI', 'GL', 'IS', 'NL', 'NO', 'SJ', 'SE', 'GB', 'GG', 'GI', 'IE', 'IM', 'JE') THEN 'NEUR'
      WHEN base_with_segment.final_country IN ('FR', 'MC', 'RE', 'IT', 'VA', 'SM', 'ES', 'PT', 'AD') THEN 'SEUR'
      WHEN base_with_segment.final_country IN ('AT', 'LI', 'CH', 'DE') THEN 'DACH'
      WHEN base_with_segment.final_country IN ('CA', 'NZ') AND base_with_segment.carving_segment = 'Mid-Market' THEN 'COMM'

      WHEN base_with_segment.carving_segment = 'Mid-Market' AND base_with_segment.final_region IN ('AMER', 'ASIA', 'ANZ', 'IN') THEN 'COMM'
      WHEN base_with_segment.final_region IS NULL THEN 'UNKNOWN'
      WHEN base_with_segment.final_region = 'LATAM' THEN 'EAST'
      WHEN base_with_segment.final_region = 'CAN' THEN 'COMM'
      --TO DO: Olga wants to add EAST/WEST as carving regions, based on highest ARR or emp count within each domestic if split
      ELSE base_with_segment.final_region
    END AS prep_region,
    CASE
      WHEN base_with_segment.carving_segment = 'SMB'
        THEN
          CASE
            WHEN base_with_segment.final_geo = 'AMER' THEN 'AMER'
            WHEN base_with_segment.final_geo = 'EMEA' THEN 'EMEA'
            WHEN base_with_segment.final_geo = 'APJ' THEN 'APJ'
            ELSE 'UNKNOWN'
          END
      WHEN base_with_segment.vertical = 'PUBSEC' THEN base_with_segment.crm_account_owner_area
        WHEN base_with_segment.final_country = 'US' AND base_with_segment.carving_segment = 'Large' AND base_with_segment.vertical = 'FINS'
          THEN
            CASE
              WHEN base_with_segment.final_state IN ('CT', 'MA', 'ME', 'NH', 'NJ', 'NY', 'PA', 'RI', 'VT', 'AS', 'DC', 'DE', 'GU', 'MD', 'MH', 'PR', 'U.S.V.I.', 'UM', 'VA', 'WV') THEN 'EAST'
              WHEN base_with_segment.final_state IN ('AK', 'HI', 'ID', 'SD', 'WA', 'WY', 'AL', 'AR', 'FL', 'GA', 'KS', 'KY', 'LA', 'MO', 'MS', 'NC', 'NE', 'OH', 'OK', 'SC', 'TN', 'CA', 'AZ', 'CO', 'NM', 'NV', 'UT', 'OR', 'IA', 'IL', 'IN', 'MI', 'MN', 'MT', 'ND', 'TX', 'WI') THEN 'WEST'
              ELSE 'UNKNOWN'
            END
      WHEN base_with_segment.final_country = 'US' AND base_with_segment.carving_segment = 'Mid-Market' AND base_with_segment.vertical = 'FINS' THEN 'COMM'
      WHEN base_with_segment.final_country = 'US' AND prep_region = 'COMM'
        THEN
        CASE
          WHEN base_with_segment.final_state IN ('CT', 'MA', 'ME', 'NH', 'NJ', 'NY', 'PA', 'RI', 'VT', 'DC', 'DE', 'GU', 'MD', 'MH', 'PR', 'U.S.V.I.', 'UM', 'VA', 'WV', 'AL', 'AR', 'FL', 'GA', 'KY', 'LA', 'MO', 'MS', 'NC', 'OH', 'SC', 'TN') THEN 'EAST'
          WHEN base_with_segment.final_state IN ('AS', 'AK', 'HI', 'ID', 'SD', 'WA', 'WY', 'KS', 'NE', 'OK', 'CA', 'AZ', 'CO', 'NM', 'NV', 'UT', 'OR', 'IA', 'IL', 'IN', 'MI', 'MN', 'MT', 'ND', 'TX', 'WI') THEN 'WEST'
          ELSE 'UNKNOWN'
        END
      WHEN base_with_segment.final_country = 'US' AND base_with_segment.carving_segment = 'Large'
        THEN
          CASE
            WHEN base_with_segment.final_state IN ('CT', 'MA', 'ME', 'NH', 'NJ', 'NY', 'PA', 'RI', 'VT') THEN 'NE'
            WHEN base_with_segment.final_state IN ('DC', 'DE', 'GU', 'MD', 'MH', 'PR', 'U.S.V.I.', 'UM', 'VA', 'WV', 'AS', 'AL', 'AR', 'FL', 'GA', 'KY', 'LA', 'MO', 'MS', 'NC', 'OH', 'SC', 'TN', 'KS', 'NE', 'OK') THEN 'SE'
            WHEN base_with_segment.final_state IN ('OR', 'AK', 'HI', 'ID', 'SD', 'WA', 'WY', 'MT', 'IA', 'IL', 'IN', 'MI', 'MN', 'ND', 'WI') THEN 'North'
            WHEN base_with_segment.final_state IN ('AZ', 'CO', 'NM', 'NV', 'UT', 'TX') THEN 'SW'
            WHEN base_with_segment.final_state = 'CA' THEN 'BAY'
            ELSE 'UNKNOWN'
          END
      WHEN base_with_segment.final_country = 'CA' THEN 'CAN'
      WHEN base_with_segment.final_country = 'BR' THEN 'BRAZIL'
      WHEN base_with_segment.final_country IN ('AI', 'AG', 'AR', 'AW', 'BS', 'BB', 'BZ', 'BM', 'BO', 'BQ', 'KY', 'CL', 'CO', 'CR', 'CU', 'CW', 'DM', 'DO', 'EC', 'SV', 'FK', 'GF', 'GD', 'GP', 'GT', 'GY', 'HT', 'HN', 'JM', 'MQ', 'MX', 'MS', 'NI', 'PA', 'PY', 'PE', 'BL', 'KN', 'LC', 'MF', 'PM', 'VC', 'SX', 'GS', 'SR', 'TT', 'TC', 'UY', 'VE', 'VG', 'WF') THEN 'LATAM'
      WHEN base_with_segment.final_country = 'JP' AND base_with_segment.carving_segment = 'Large' THEN 'JPENT'
      WHEN base_with_segment.final_country = 'JP' THEN 'JPCOMM'
      WHEN base_with_segment.final_country IN ('AQ', 'AU', 'BD', 'BT', 'IO', 'BN', 'KH', 'CX', 'CC', 'CK', 'FJ', 'PF', 'TF', 'HM', 'IN', 'ID', 'KI', 'KP', 'KR', 'LA', 'MY', 'MV', 'MH', 'MN', 'MM', 'NR', 'NP', 'NC', 'NZ', 'NU', 'NF', 'PG', 'PH', 'PN', 'WS', 'SG', 'SB', 'LK', 'TW', 'TH', 'TL', 'TK', 'TO', 'TV', 'VU', 'VN')
        THEN
          CASE
            WHEN base_with_segment.carving_segment = 'Large'
              THEN
                CASE
                  WHEN base_with_segment.final_country IN ('AQ', 'BN', 'KH', 'CC', 'TF', 'ID', 'KP', 'KR', 'LA', 'MY', 'MN', 'MM', 'PH', 'SG', 'TW', 'TH', 'VN') THEN 'ASIA'
                  WHEN base_with_segment.final_country IN ('AU', 'CX', 'CK', 'FJ', 'PF', 'HM', 'IO', 'KI', 'MH', 'NR', 'NC', 'NU', 'NF', 'PG', 'PN', 'WS', 'SB', 'TL', 'TK', 'TO', 'TV', 'VU') THEN 'ANZ'
                  WHEN base_with_segment.final_country IN ('BD', 'BT', 'IN', 'MV', 'NP', 'LK') THEN 'IN'
                  WHEN base_with_segment.final_country = 'NZ' THEN 'COMM'
                END
            ELSE 'COMM'
          END
      WHEN base_with_segment.final_country IN ('AT', 'LI', 'CH') AND base_with_segment.carving_segment = 'Large' THEN 'ALPS'
      WHEN base_with_segment.final_country IN ('AT', 'LI', 'CH') THEN 'ALPS_COMM'
      WHEN base_with_segment.final_country = 'DE' AND base_with_segment.carving_segment = 'Large' THEN 'DE'
      WHEN base_with_segment.final_country = 'DE' THEN 'DE_COMM'
      WHEN base_with_segment.final_country IN ('CZ', 'HU', 'PL', 'RO', 'SK', 'AM', 'AZ', 'GE', 'KG', 'KZ', 'MD', 'TJ', 'UA', 'UZ', 'LT', 'LV', 'EE') THEN 'EGC'
      WHEN base_with_segment.final_country IN ('DZ', 'EH', 'MA', 'TN', 'AL', 'BA', 'CY', 'GR', 'HR', 'ME', 'MK', 'MT', 'RS', 'SI', 'BG', 'IL', 'TR') THEN 'MED'
      WHEN base_with_segment.final_country IN ('IT', 'VA', 'SM') AND base_with_segment.carving_segment = 'Large' THEN 'Italy'
      WHEN base_with_segment.final_country IN ('ES', 'PT', 'AD') AND base_with_segment.carving_segment = 'Large' THEN 'Iberia'
      WHEN base_with_segment.final_country IN ('IT', 'VA', 'SM', 'ES', 'PT', 'AD', 'FR', 'MC', 'RE') AND base_with_segment.carving_segment = 'Mid-Market' THEN 'SEUR_COMM'
      WHEN base_with_segment.final_country IN ('FR', 'MC', 'RE') AND base_with_segment.carving_segment = 'Large' THEN 'FR'
      WHEN base_with_segment.final_country IN ('AF', 'AO', 'BH', 'BJ', 'BW', 'BF', 'BI', 'CM', 'CV', 'CF', 'TD', 'KM', 'CG', 'CD', 'CI', 'DJ', 'EG', 'GQ', 'ER', 'ET', 'GA', 'GM', 'GH', 'GN', 'GW', 'KE', 'KW', 'LS', 'LR', 'LY', 'MG', 'MW', 'ML', 'MR', 'MU', 'YT', 'MZ', 'NA', 'NE', 'NG', 'OM', 'PK', 'QA', 'RW', 'SH', 'ST', 'SA', 'SN', 'SC', 'SL', 'SO', 'ZA', 'SS', 'SD', 'SZ', 'TZ', 'TG', 'TM', 'UG', 'AE', 'YE', 'ZM', 'ZW') THEN 'META'
      WHEN base_with_segment.final_country IN ('BY', 'RU') THEN 'RUS'
      WHEN base_with_segment.final_country IN ('AX', 'BV', 'DK', 'FO', 'FI', 'GL', 'IS', 'NL', 'NO', 'SJ', 'SE', 'BE', 'LU') AND base_with_segment.carving_segment = 'Large' THEN 'NORNET'
      WHEN base_with_segment.final_country IN ('AX', 'BV', 'DK', 'FO', 'FI', 'GL', 'IS', 'NL', 'NO', 'SJ', 'SE', 'BE', 'LU') THEN 'NORNET_COMM'
      WHEN base_with_segment.final_country IN ('GB', 'GG', 'GI', 'IE', 'IM', 'JE') AND base_with_segment.carving_segment = 'Large' THEN 'UKI'
      WHEN base_with_segment.final_country IN ('GB', 'GG', 'GI', 'IE', 'IM', 'JE') THEN 'UKI_COMM'

      WHEN base_with_segment.final_country IN ('CN', 'HK', 'MO') THEN 'JIHU'
      ELSE 'UNKNOWN'
    END AS carving_area,

    CASE 
      WHEN vertical = 'PUBSEC' THEN 'PUBSEC'
      WHEN vertical = 'FINS' THEN 'FINS'
      WHEN carving_area IN ('EGC', 'MED', 'META') THEN 'EMRG'
      WHEN carving_area IN ('SW', 'North', 'BAY') THEN 'WEST'
      WHEN carving_area IN ('SE', 'NE') THEN 'EAST'
      WHEN carving_area IN ('NORNET_COMM', 'ALPS_COMM', 'DE_COMM', 'UKI_COMM', 'SEUR_COMM') THEN 'COMM'
      ELSE prep_region
    END AS carving_region
  FROM base_with_segment
),

parent_industry_mode AS (
  SELECT
    base_with_area.global_ultimate_parent_account_id AS parent_id,
    base_with_area.parent_industry                   AS industry,
    COUNT(*)                                         AS industry_count,
    ROW_NUMBER() OVER (
      PARTITION BY base_with_area.global_ultimate_parent_account_id
      ORDER BY COUNT(*) DESC, base_with_area.parent_industry
    )                                                AS rn
  FROM base_with_area
  WHERE base_with_area.parent_industry IS NOT NULL
  GROUP BY base_with_area.global_ultimate_parent_account_id, base_with_area.parent_industry
),

parent_lam_calc AS (
  SELECT
    base_with_area.global_ultimate_parent_account_id AS parent_id,
    pim.industry                                     AS parent_industry,
    MAX(base_with_area.global_max_emp_count)         AS parent_total_emp_count,
    SUM(arr.cur_arr)                                 AS parent_total_arr,

    CASE
      WHEN SUM(CASE WHEN base_with_area.carving_segment = 'PubSec' THEN 1 ELSE 0 END) >= COUNT(*) * 0.75
        THEN 'PubSec'
      WHEN MAX(base_with_area.global_max_emp_count) IS NULL THEN NULL
      WHEN MAX(base_with_area.global_max_emp_count) > 4000 THEN 'Large'
      WHEN MAX(base_with_area.global_max_emp_count) > 250 THEN 'Mid-Market'
      ELSE 'SMB'
    END                                              AS calculated_segment

  FROM base_with_area
  LEFT JOIN parent_industry_mode AS pim
    ON base_with_area.global_ultimate_parent_account_id = pim.parent_id
      AND pim.rn = 1
  LEFT JOIN arr
    ON base_with_area.dim_crm_account_id = arr.dim_crm_account_id
  GROUP BY base_with_area.global_ultimate_parent_account_id, pim.industry
),

parent_lam_with_calc AS (
  SELECT
    p.*,
    dp.median_dev_pct AS dev_pct_used,
    CASE
      WHEN COALESCE(p.parent_total_emp_count, 0) > 0 AND dp.median_dev_pct IS NOT NULL
        THEN ROUND(p.parent_total_emp_count * dp.median_dev_pct / 100)
    END               AS parent_estimated_dev_count,
    CASE
      WHEN COALESCE(p.parent_total_emp_count, 0) > 0 AND dp.median_dev_pct IS NOT NULL
        THEN LEAST(
            GREATEST(
              0,
              ROUND(p.parent_total_emp_count * dp.median_dev_pct / 100 * 780) - COALESCE(p.parent_total_arr, 0)
            ),
            10000000
          )
    END               AS parent_lam_2_0
  FROM parent_lam_calc AS p
  LEFT JOIN dev_percentages AS dp
    ON p.parent_industry = dp.industry
      AND p.calculated_segment = dp.segment
),

domestic_parent_regions AS (
  SELECT
    base_with_area.global_ultimate_parent_account_id  AS parent_id,
    base_with_area.du_region,
    MAX(CASE WHEN arr.cur_arr > 0 THEN 1 ELSE 0 END)  AS has_customer,
    COUNT(DISTINCT base_with_area.dim_crm_account_id) AS child_count,
    MAX(base_with_area.child_account_employee_count)  AS domestic_parent_max_emp_count

  FROM base_with_area
  LEFT JOIN arr
    ON base_with_area.dim_crm_account_id = arr.dim_crm_account_id
  WHERE base_with_area.du_region IS NOT NULL
  GROUP BY base_with_area.global_ultimate_parent_account_id, base_with_area.du_region

),

valid_domestic_parents AS (
  SELECT *
  FROM domestic_parent_regions
  WHERE has_customer = 1 OR (has_customer = 0 AND child_count > 0)

),

domestic_parent_totals AS (
  SELECT
    parent_id,
    SUM(domestic_parent_max_emp_count) AS sum_of_domestic_parent_max_emp_counts,
    COUNT(*)                           AS number_of_domestic_parents
  FROM valid_domestic_parents
  GROUP BY parent_id

),

domestic_parent_arr AS (
  SELECT
    base_with_area.global_ultimate_parent_account_id AS parent_id,
    base_with_area.du_region,
    SUM(arr.cur_arr)   AS domestic_parent_cur_arr,
    SUM(arr.cur_seats) AS domestic_parent_cur_seats,
    SUM(arr.cur_premium_seats) AS dp_total_premium_seats,
    SUM(arr.cur_premium_arr)   AS dp_total_premium_arr,
    SUM(arr.cur_ultimate_seats) AS dp_total_ultimate_seats,
    SUM(arr.cur_ultimate_arr)   AS dp_total_ultimate_arr,
    SUM(COALESCE(versioning."Total Ultimate Seats on Gitlab 18.2+", 0)) AS dp_total_ultimate_182_seats,
    SUM(COALESCE(versioning."Total Premium Seats on Gitlab 18.2+", 0))  AS dp_total_premium_182_seats,
    SUM(COALESCE(versioning.unknown_version_seats, 0))                  AS dp_total_unknown_version_seats,
    SUM(COALESCE(saas.cur_saas_seats, 0))                               AS dp_total_saas_seats,
    SUM(COALESCE(duo.duo_arr, 0))                                       AS dp_total_duo_arr,
    SUM(CASE WHEN ci.ci_utilization IS NOT NULL 
        THEN ci.ci_utilization * COALESCE(arr.cur_seats, 0) 
        ELSE 0 
    END) AS dp_weighted_ci_sum,
    SUM(CASE WHEN ci.ci_utilization IS NOT NULL 
        THEN COALESCE(arr.cur_seats, 0) 
        ELSE 0 
    END) AS dp_seats_with_ci,
    SUM(COALESCE(op.fy27_op, 0)) AS dp_total_fy27_open_pipe,
    MAX(base_with_area.max_pte_score) AS dp_max_pte_score,
    MIN(base_with_area.min_ptc_score) AS dp_min_ptc_score,
    MAX(GREATEST(COALESCE(base_with_area.max_trial_ptp_score, 0), 
                 COALESCE(base_with_area.max_free_ptp_score, 0))) AS dp_max_ptp_score,
    MAX(CASE WHEN arr.cur_ultimate_arr > 0 THEN 1 ELSE 0 END) AS dp_has_ultimate_arr,
    MAX(base_with_area.industry_group) AS dp_industry_group, 
    SUM(COALESCE(arr.cur_dedicated_arr, 0)) AS dp_total_dedicated_arr
  FROM base_with_area
  LEFT JOIN arr
    ON base_with_area.dim_crm_account_id = arr.dim_crm_account_id
  LEFT JOIN ci_utilization AS ci
    ON base_with_area.dim_crm_account_id = ci.dim_crm_account_id
  LEFT JOIN version_18_2_seat_count_cte_2 AS versioning
    ON base_with_area.dim_crm_account_id = versioning.dim_crm_account_id
  LEFT JOIN saas_seats AS saas
    ON base_with_area.dim_crm_account_id = saas.dim_crm_account_id
  LEFT JOIN duo_arr AS duo
    ON base_with_area.dim_crm_account_id = duo.dim_crm_account_id
  LEFT JOIN op
    ON base_with_area.dim_crm_account_id = op.dim_crm_account_id
  WHERE base_with_area.du_region IS NOT NULL
    AND base_with_area.final_geo IS NOT NULL
  GROUP BY 
    base_with_area.global_ultimate_parent_account_id,
    base_with_area.du_region

),

parent_pe_flag AS (
  SELECT
    global_ultimate_parent_account_id                                                                                     AS parent_id,
    SUM(is_pe_investment_sic)                                                                                             AS child_pe_sic_count,
    COUNT(DISTINCT dim_crm_account_id)                                                                                    AS total_child_accounts,
    CASE WHEN SUM(is_pe_investment_sic) > 0 THEN 1 ELSE 0 END                                                             AS has_pe_sic_code
  FROM base_with_regions
  GROUP BY 1
),

account_icp_tier AS (
  SELECT
    base_with_area.dim_crm_account_id,
    CASE
      WHEN (MAX(base_with_area.f500) = 1 OR MAX(base_with_area.target_industry) = 1) 
        AND (MAX(base_with_area.global_max_emp_count) > 250 OR MAX(base_with_area.parent_revenue) > 40000000) 
      THEN 'ICP Tier 1'
      WHEN MAX(base_with_area.expanded_industry_only) = 1 
        AND (MAX(base_with_area.global_max_emp_count) > 250 OR MAX(base_with_area.parent_revenue) > 40000000) 
      THEN 'ICP Tier 2'
      ELSE 'Non-ICP'
    END AS icp_tier
  FROM base_with_area
  GROUP BY base_with_area.dim_crm_account_id

)

SELECT
  --add error handling for null global_ultimate_parent_account_ids
  COALESCE(base_with_area.global_ultimate_parent_account_id, base_with_area.dim_crm_account_id)                           AS global_ultimate_parent_account_id,
  COALESCE(base_with_area.global_ultimate_parent_account_name, base_with_area.crm_account_name)                           AS global_ultimate_parent_account_name,
  base_with_area.* EXCLUDE (global_ultimate_parent_account_id, global_ultimate_parent_account_name, carving_segment, carving_geo, carving_region, carving_area),

  -- Apply exceptions with priority: child exception > parent exception > calculated value
  COALESCE(ce.carving_segment, pe.carving_segment, base_with_area.carving_segment) AS carving_segment,
  COALESCE(ce.carving_geo, pe.carving_geo, base_with_area.carving_geo) AS carving_geo,
  COALESCE(ce.carving_region, pe.carving_region, base_with_area.carving_region) AS carving_region,
  COALESCE(ce.carving_area, pe.carving_area, base_with_area.carving_area) AS carving_area,
  ce.exceptions_comment AS child_exception_comment,

  COALESCE(ci.ci_utilization, 0)                                                                                          AS ci_utilization,
  COALESCE(duo.duo_arr, 0)                                                                                                AS duo_arr,
  COALESCE(versioning."Total Ultimate Seats on Gitlab 18.2+", 0)                                                          AS "Total Ultimate Seats on Gitlab 18.2+",
  COALESCE(versioning."Total Premium Seats on Gitlab 18.2+", 0)                                                           AS "Total Premium Seats on Gitlab 18.2+",
  COALESCE(versioning.unknown_version_seats, 0)                                                                           AS unknown_version_seats,
  COALESCE(saas.cur_saas_seats, 0)                                                                                        AS cur_saas_seats,
  open_renewal_opps.count_of_open_renewal_opportunities__c,
  CASE WHEN arr.cur_arr > 0 THEN 'Customer'
    ELSE 'Prospect'
  END                                                                                                                     AS account_type,
  
  icp.icp_tier                                                                                                            AS icp_tier,

  dp.median_dev_pct                                                                                                       AS child_dev_pct,

  vdp.domestic_parent_max_emp_count,
  dpt.sum_of_domestic_parent_max_emp_counts,
  ROUND(base_with_area.child_account_employee_count * dp.median_dev_pct / 100)                                            AS lam_dev_count_child,
  plc.parent_estimated_dev_count                                                                                          AS lam_dev_count_parent, 
  plc.parent_lam_2_0                                                                                                      AS parent_lam_total,
  ROUND(plc.parent_lam_2_0 * vdp.domestic_parent_max_emp_count / NULLIF(dpt.sum_of_domestic_parent_max_emp_counts, 0), 2) AS parent_lam_distributed,

  dpt.number_of_domestic_parents                                                                                          AS dpa_count,
  CASE WHEN dpt.number_of_domestic_parents = 1 THEN 1 ELSE 0 END                                                          AS is_single_dpa_upa,
  CASE 
    WHEN dpt.number_of_domestic_parents = 1 THEN plc.parent_lam_2_0
    ELSE ROUND(plc.parent_lam_2_0 * vdp.domestic_parent_max_emp_count / 
        NULLIF(dpt.sum_of_domestic_parent_max_emp_counts, 0), 2)
  END                                                                                                                     AS domestic_parent_lam,
  CASE 
    WHEN dpa.dp_max_pte_score = 5 THEN 1.00
    WHEN dpa.dp_max_pte_score = 4 THEN 0.95
    WHEN dpa.dp_max_pte_score = 3 THEN 0.90
    WHEN dpa.dp_max_pte_score = 2 THEN 0.85
    WHEN dpa.dp_max_pte_score = 1 THEN 0.75
    ELSE 0.90
  END                                                                                                                     AS pte_multiplier,
  CASE 
      WHEN dpa.dp_min_ptc_score = 5 THEN 1.00
      WHEN dpa.dp_min_ptc_score = 4 THEN 0.95
      WHEN dpa.dp_min_ptc_score = 3 THEN 0.85
      WHEN dpa.dp_min_ptc_score = 2 THEN 0.70
      WHEN dpa.dp_min_ptc_score = 1 THEN 0.55
      ELSE 1.00
  END                                                                                                                     AS ptc_multiplier,
  CASE 
      WHEN dpa.dp_max_ptp_score = 5 THEN 1.00
      WHEN dpa.dp_max_ptp_score = 4 THEN 0.95
      WHEN dpa.dp_max_ptp_score = 3 THEN 0.85
      WHEN dpa.dp_max_ptp_score = 2 THEN 0.75
      WHEN dpa.dp_max_ptp_score = 1 THEN 0.65
      ELSE 0.85                                         
  END                                                                                                                     AS ptp_multiplier,

  GREATEST(0.50, pte_multiplier * ptc_multiplier)                                                                         AS combined_customer_multiplier,

  COALESCE(dpa.dp_total_ultimate_182_seats, 0) AS dp_duo_dap_ultimate_eligible_seats,
  COALESCE(dpa.dp_total_premium_182_seats, 0)  AS dp_duo_dap_premium_eligible_seats,
  CASE 
    WHEN (dp_duo_dap_ultimate_eligible_seats + dp_duo_dap_premium_eligible_seats) > 0 
      THEN GREATEST(0,
        (239.40 * dp_duo_dap_ultimate_eligible_seats) +   -- 39.90 × 12 × 0.5
        (119.40 * dp_duo_dap_premium_eligible_seats) -    -- 19.90 × 12 × 0.5
        COALESCE(dpa.dp_total_duo_arr, 0)
      )
    WHEN COALESCE(dpa.dp_total_unknown_version_seats, 0) > 0 
      THEN GREATEST(0,
        (
          (239.40 * COALESCE(dpa.dp_total_ultimate_seats, 0)) +
          (119.40 * COALESCE(dpa.dp_total_premium_seats, 0)) -
          COALESCE(dpa.dp_total_duo_arr, 0)
        ) * 0.10  -- 10% credit for unknown version
      )
    ELSE 0
  END AS dp_duo_dap_opportunity,

  -- Duo+DAP Score (capped at 2.0)
  LEAST(DIV0(dp_duo_dap_opportunity, 1000000), 2) AS duo_dap_score,

  DIV0(dpa.dp_weighted_ci_sum, dpa.dp_seats_with_ci) AS dp_weighted_ci_utilization,
  CASE 
    WHEN dp_weighted_ci_utilization >= 1.00 THEN 1.00
    WHEN dp_weighted_ci_utilization >= 0.75 THEN 0.75
    WHEN dp_weighted_ci_utilization >= 0.50 THEN 0.50
    WHEN dp_weighted_ci_utilization >= 0.25 THEN 0.25
    ELSE 0.10
  END AS dp_ci_weight,

  LEAST(
    DIV0(dp_ci_weight * COALESCE(dpa.dp_total_premium_seats, 0) * 400, 1000000), 
    1
  ) AS ultimate_upgrade_score,

  CASE 
    WHEN dpt.number_of_domestic_parents = 1 THEN plc.parent_estimated_dev_count
    ELSE ROUND(plc.parent_estimated_dev_count * vdp.domestic_parent_max_emp_count / 
         NULLIF(dpt.sum_of_domestic_parent_max_emp_counts, 0), 0)
  END AS dpa_lam_dev_count,

  CASE 
    WHEN COALESCE(dpa.dp_total_dedicated_arr, 0) > 0 THEN 0

    WHEN base_with_area.industry_group IN ('FinServ', 'Aerospace & Defense', 'HLS', 'Telcom', 'Automotive', 'Media', 'Public Services')
      AND COALESCE(dpa.dp_total_ultimate_arr, 0) > 0
      AND DIV0(COALESCE(dpa.dp_total_saas_seats, 0), NULLIF(dpa.domestic_parent_cur_seats, 0)) <= 0.5
      AND (
        CASE 
          WHEN dpt.number_of_domestic_parents = 1 THEN plc.parent_estimated_dev_count
          ELSE ROUND(plc.parent_estimated_dev_count * vdp.domestic_parent_max_emp_count / 
               NULLIF(dpt.sum_of_domestic_parent_max_emp_counts, 0), 0)
        END
      ) >= 500
    THEN 
      LEAST(
        CASE 
          WHEN COALESCE(dpa.dp_total_ultimate_seats, 0) >= 500 THEN 1.0
          ELSE 0.5
        END
        * 
        DIV0(
          CASE 
            WHEN (
              CASE 
                WHEN dpt.number_of_domestic_parents = 1 THEN plc.parent_estimated_dev_count
                ELSE ROUND(plc.parent_estimated_dev_count * vdp.domestic_parent_max_emp_count / 
                     NULLIF(dpt.sum_of_domestic_parent_max_emp_counts, 0), 0)
              END
            ) <= 3000 THEN 500000    
            WHEN (
              CASE 
                WHEN dpt.number_of_domestic_parents = 1 THEN plc.parent_estimated_dev_count
                ELSE ROUND(plc.parent_estimated_dev_count * vdp.domestic_parent_max_emp_count / 
                     NULLIF(dpt.sum_of_domestic_parent_max_emp_counts, 0), 0)
              END
            ) BETWEEN 3001 AND 5000 THEN 900000
            WHEN (
              CASE 
                WHEN dpt.number_of_domestic_parents = 1 THEN plc.parent_estimated_dev_count
                ELSE ROUND(plc.parent_estimated_dev_count * vdp.domestic_parent_max_emp_count / 
                     NULLIF(dpt.sum_of_domestic_parent_max_emp_counts, 0), 0)
              END
            ) BETWEEN 5001 AND 10000 THEN 1600000
            WHEN (
              CASE 
                WHEN dpt.number_of_domestic_parents = 1 THEN plc.parent_estimated_dev_count
                ELSE ROUND(plc.parent_estimated_dev_count * vdp.domestic_parent_max_emp_count / 
                     NULLIF(dpt.sum_of_domestic_parent_max_emp_counts, 0), 0)
              END
            ) BETWEEN 10001 AND 25000 THEN 2100000
            WHEN (
              CASE 
                WHEN dpt.number_of_domestic_parents = 1 THEN plc.parent_estimated_dev_count
                ELSE ROUND(plc.parent_estimated_dev_count * vdp.domestic_parent_max_emp_count / 
                     NULLIF(dpt.sum_of_domestic_parent_max_emp_counts, 0), 0)
              END
            ) > 25000 THEN 2500000
            ELSE 0
          END,
          1000000
        ),
        2.5 
      )
    ELSE 0
  END AS dedicated_score,

  GREATEST(0, 
    ROUND(
      CASE 
        WHEN dpt.number_of_domestic_parents = 1 THEN plc.parent_estimated_dev_count
        ELSE plc.parent_estimated_dev_count * vdp.domestic_parent_max_emp_count / 
             NULLIF(dpt.sum_of_domestic_parent_max_emp_counts, 0)
      END - COALESCE(dpa.domestic_parent_cur_seats, 0), 
      0
    )
  ) AS remaining_seats,
  ROUND(remaining_seats * DIV0(dpa.domestic_parent_cur_arr, dpa.domestic_parent_cur_seats), 0) AS remaining_seat_opportunity,
  LEAST(DIV0(remaining_seat_opportunity, 1000000) * 0.25, 1) AS seat_score,
  DIV0(dpa.dp_total_fy27_open_pipe, 1000000) * 0.25 AS open_pipe_score,
  ROUND(duo_dap_score + ultimate_upgrade_score + dedicated_score + seat_score, 2) AS customer_score_base,

  ROUND(customer_score_base * combined_customer_multiplier, 2) AS customer_score_adjusted,
  GREATEST(open_pipe_score, customer_score_adjusted) AS customer_score,

  -- NEW: Prospect Score Calculation
      CASE
        WHEN COALESCE(dpa.domestic_parent_cur_arr, 0) > 0 THEN 0  -- DPAs with any ARR get 0 prospect score
        WHEN COALESCE(ce.carving_segment, pe.carving_segment, base_with_area.carving_segment) = 'SMB' THEN 0
        ELSE DIV0(
          CASE 
            WHEN dpt.number_of_domestic_parents = 1 THEN plc.parent_lam_2_0
            ELSE ROUND(plc.parent_lam_2_0 * vdp.domestic_parent_max_emp_count / 
                  NULLIF(dpt.sum_of_domestic_parent_max_emp_counts, 0), 2)
          END * ptp_multiplier, 
          1000000
        )
      END                                                                                                                 AS prospect_score,
  COALESCE(arr.cur_dedicated_arr, 0)                                                                                      AS cur_dedicated_arr,

  COALESCE(atr.fy24_atr, 0)                                                                                               AS fy24_atr,
  COALESCE(atr.fy25_atr, 0)                                                                                               AS fy25_atr,
  COALESCE(atr.fy26_atr, 0)                                                                                               AS fy26_atr,
  COALESCE(atr.fy27_atr, 0)                                                                                               AS fy27_atr,
  COALESCE(atr.fy25_sub_atr, 0)                                                                                           AS fy25_sub_atr,
  COALESCE(atr.fy26_sub_atr, 0)                                                                                           AS fy26_sub_atr,
  COALESCE(atr.fy27_sub_atr, 0)                                                                                           AS fy27_sub_atr,
  COALESCE(net_arr_ttm.ttm_net_arr, 0)                                                                                    AS ttm_net_arr,
  COALESCE(net_arr_ttm.ttm_net_arr_non_web, 0)                                                                            AS ttm_net_arr_non_web,
  COALESCE(op.fy25_op, 0)                                                                                                 AS fy25_open_pipe,
  COALESCE(op.fy26_op, 0)                                                                                                 AS fy26_open_pipe,
  COALESCE(op.fy27_op, 0)                                                                                                 AS fy27_open_pipe,
  COALESCE(pg.fy23_pg, 0)                                                                                                 AS fy23_pipe_gen,
  COALESCE(pg.fy24_pg, 0)                                                                                                 AS fy24_pipe_gen,
  COALESCE(pg.fy25_pg, 0)                                                                                                 AS fy25_pipe_gen,
  COALESCE(pg.fy26_pg, 0)                                                                                                 AS fy26_pipe_gen,
  COALESCE(ps_pg.fy25_ps_pg, 0)                                                                                           AS fy25_ps_pipe_gen,
  COALESCE(ps_pg.fy26_ps_pg, 0)                                                                                           AS fy26_ps_pg_pipe_gen,
  COALESCE(arr.fy22_arr, 0)                                                                                               AS fy22_arr,
  COALESCE(arr.fy23_arr, 0)                                                                                               AS fy23_arr,
  COALESCE(arr.fy24_arr, 0)                                                                                               AS fy24_arr,
  COALESCE(arr.fy25_arr, 0)                                                                                               AS fy25_arr,
  COALESCE(arr.fy26_arr, 0)                                                                                               AS fy26_arr,
  COALESCE(arr.fy22_seats, 0)                                                                                             AS fy22_seats,
  COALESCE(arr.fy23_seats, 0)                                                                                             AS fy23_seats,
  COALESCE(arr.fy24_seats, 0)                                                                                             AS fy24_seats,
  COALESCE(arr.fy25_seats, 0)                                                                                             AS fy25_seats,
  COALESCE(arr.fy26_seats, 0)                                                                                             AS fy26_seats,
  COALESCE(arr.cur_seats, 0)                                                                                              AS cur_seats,
  COALESCE(arr.cur_arr, 0)                                                                                                AS cur_arr,
  COALESCE(arr.py_cur_arr, 0)                                                                                             AS py_cur_arr,
  COALESCE(arr.py2_cur_arr, 0)                                                                                            AS py2_cur_arr,
  COALESCE(arr.cur_ultimate_arr, 0)                                                                                       AS cur_ultimate_arr,
  COALESCE(arr.cur_premium_arr, 0)                                                                                        AS cur_premium_arr,
  COALESCE(arr.cur_ultimate_seats, 0)                                                                                     AS cur_ultimate_seats,
  COALESCE(arr.cur_premium_seats, 0)                                                                                      AS cur_premium_seats,
  COALESCE(net_arr_fiscal.fy23_net_arr, 0)                                                                                AS fy23_net_arr,
  COALESCE(net_arr_fiscal.fy24_net_arr, 0)                                                                                AS fy24_net_arr,
  COALESCE(net_arr_fiscal.fy25_net_arr, 0)                                                                                AS fy25_net_arr,
  COALESCE(net_arr_fiscal.fy26_net_arr, 0)                                                                                AS fy26_net_arr,
  COALESCE(net_arr_fiscal.fy23_churn_contraction_arr, 0)                                                                  AS fy23_churn_contraction_arr,
  COALESCE(net_arr_fiscal.fy24_churn_contraction_arr, 0)                                                                  AS fy24_churn_contraction_arr,
  COALESCE(net_arr_fiscal.fy25_churn_contraction_arr, 0)                                                                  AS fy25_churn_contraction_arr,
  COALESCE(net_arr_fiscal.fy26_churn_contraction_arr, 0)                                                                  AS fy26_churn_contraction_arr,
  COALESCE(pef.child_pe_sic_count, 0)                                                                                     AS parent_child_pe_sic_count,
  COALESCE(pef.has_pe_sic_code, 0)                                                                                        AS parent_has_pe_sic_code
FROM base_with_area
LEFT JOIN open_renewal_opps
  ON base_with_area.dim_crm_account_id = open_renewal_opps.dim_crm_account_id
LEFT JOIN atr
  ON base_with_area.dim_crm_account_id = atr.dim_crm_account_id
LEFT JOIN net_arr_ttm
  ON base_with_area.dim_crm_account_id = net_arr_ttm.dim_crm_account_id
LEFT JOIN op
  ON base_with_area.dim_crm_account_id = op.dim_crm_account_id
LEFT JOIN pg
  ON base_with_area.dim_crm_account_id = pg.dim_crm_account_id
LEFT JOIN ps_pg
  ON base_with_area.dim_crm_account_id = ps_pg.dim_crm_account_id
LEFT JOIN arr
  ON base_with_area.dim_crm_account_id = arr.dim_crm_account_id
LEFT JOIN net_arr_fiscal
  ON base_with_area.dim_crm_account_id = net_arr_fiscal.dim_crm_account_id
LEFT JOIN ci_utilization AS ci
  ON base_with_area.dim_crm_account_id = ci.dim_crm_account_id
LEFT JOIN version_18_2_seat_count_cte_2 AS versioning
  ON base_with_area.dim_crm_account_id = versioning.dim_crm_account_id
LEFT JOIN duo_arr AS duo
  ON base_with_area.dim_crm_account_id = duo.dim_crm_account_id
LEFT JOIN saas_seats AS saas
  ON base_with_area.dim_crm_account_id = saas.dim_crm_account_id
LEFT JOIN dev_percentages AS dp
  ON base_with_area.parent_industry = dp.industry
    AND base_with_area.carving_segment = dp.segment
LEFT JOIN parent_lam_with_calc AS plc
  ON base_with_area.global_ultimate_parent_account_id = plc.parent_id
LEFT JOIN valid_domestic_parents AS vdp
  ON base_with_area.global_ultimate_parent_account_id = vdp.parent_id
    AND base_with_area.du_region = vdp.du_region
LEFT JOIN domestic_parent_totals AS dpt
  ON base_with_area.global_ultimate_parent_account_id = dpt.parent_id
LEFT JOIN domestic_parent_arr AS dpa
  ON base_with_area.global_ultimate_parent_account_id = dpa.parent_id
    AND base_with_area.du_region = dpa.du_region
LEFT JOIN child_exceptions AS ce
  ON base_with_area.dim_crm_account_id = ce.dim_crm_account_id
LEFT JOIN parent_exceptions AS pe
  ON base_with_area.global_ultimate_parent_account_id = pe.global_ultimate_parent_account_id
    AND base_with_area.du_region = pe.du_region
LEFT JOIN parent_pe_flag AS pef
  ON base_with_area.global_ultimate_parent_account_id = pef.parent_id
LEFT JOIN account_icp_tier AS icp
  ON base_with_area.dim_crm_account_id = icp.dim_crm_account_id
