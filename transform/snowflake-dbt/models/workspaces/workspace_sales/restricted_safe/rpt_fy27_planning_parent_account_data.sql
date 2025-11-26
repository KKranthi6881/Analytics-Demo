{{ simple_cte([
    ('sfdc_account_source', 'sfdc_account_source'),
    ('dim_crm_account_daily_snapshot', 'dim_crm_account_daily_snapshot'),
    ('rpt_fy27_planning_account_data', 'rpt_fy27_planning_account_data')
])
}},

account AS (

  SELECT *
  FROM {{ source('salesforce', 'account') }}

),

icp_f500_accounts AS (

  SELECT *
  FROM prod.boneyard.icp_f500_accounts

),

dev_percentages_raw AS (
  SELECT 
    subq.parent_lam_industry_acct_heirarchy__c AS industry,
    subq.parent_crm_account_sales_segment AS segment,
    ROUND(MEDIAN(subq.parent_lam_max_decision_makers_linkedin__c * 100.0 / 
                 subq.parent_crm_account_max_family_employee), 2) AS median_dev_pct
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
  GROUP BY subq.parent_lam_industry_acct_heirarchy__c, subq.parent_crm_account_sales_segment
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

fy27_base AS (
  SELECT 
    dim_crm_account_id AS child_id,
    crm_account_name,
    global_ultimate_parent_account_id AS parent_id,
    global_ultimate_parent_account_name,
    current_global_account_owner_name,
    final_geo,
    du_region,
    parent_industry,
    carving_area,
    carving_segment,
    child_account_billingcountrycode,
    child_account_billingstatecode,
    child_account_billingcity,
    child_account_billingpostalcode,
    global_ultimate_billingcountrycode,
    global_ultimate_billingstatecode,
    global_ultimate_billingcity,
    global_ultimate_billingpostalcode,
    child_account_employee_count,  
    global_max_emp_count,
    carving_geo,
    carving_region,
    crm_account_owner_geo,          
    crm_account_owner_region,        
    crm_account_owner_user_segment,  
    crm_account_owner_area,
    pubsec_type,
    cur_arr,
    cur_premium_arr,
    cur_ultimate_arr,
    target_industry,
    high_ptp,
    py_cur_arr,
    py2_cur_arr,
    cur_seats,
    fy22_arr,
    fy23_arr,
    fy24_arr,
    fy25_arr,
    fy26_arr,
    fy25_seats,
    fy26_seats,
    cur_premium_seats,
    cur_ultimate_seats,
    fy23_net_arr,
    fy24_net_arr,
    fy25_net_arr,
    fy26_net_arr,
    fy25_churn_contraction_arr,
    fy26_churn_contraction_arr,
    fy26_open_pipe,
    fy27_open_pipe,
    fy25_pipe_gen,
    fy26_pipe_gen,
    fy26_atr,
    fy27_atr,
    fy27_sub_atr,
    ttm_net_arr,
    duo_arr,
    icp_tier,
    lam_dev_count_parent,
    lam_dev_count_child,
    sic_code,
    is_pe_investment_sic
  FROM rpt_fy27_planning_account_data
  WHERE (du_region != 'JIHU' OR du_region IS NULL)
    AND carving_segment NOT IN ('JIHU')
),

no_split_parent_exceptions AS (
  SELECT 
    '00161000002xBZGAA2' AS parent_id, 'AMER' AS carving_geo, 'WEST' AS carving_region, 'NORTH' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '0016100001NHZXgAAP' AS parent_id, 'AMER' AS carving_geo, 'WEST' AS carving_region, 'BAY' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '00161000004bZPDAA2' AS parent_id, 'AMER' AS carving_geo, 'WEST' AS carving_region, 'BAY' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '00161000004yKzLAAU' AS parent_id, 'AMER' AS carving_geo, 'WEST' AS carving_region, 'BAY' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '0016100000W3B8NAAV' AS parent_id, 'AMER' AS carving_geo, 'COMM' AS carving_region, 'CAN' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '00161000004zrG3AAI' AS parent_id, 'AMER' AS carving_geo, 'FINS' AS carving_region, 'EAST' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '00161000003QEzIAAW' AS parent_id, 'AMER' AS carving_geo, 'FINS' AS carving_region, 'EAST' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '0016100001HGPYwAAP' AS parent_id, 'AMER' AS carving_geo, 'EAST' AS carving_region, 'NE' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '00161000008ptefAAA' AS parent_id, 'AMER' AS carving_geo, 'WEST' AS carving_region, 'NORTH' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '0016100001QRxpHAAT' AS parent_id, 'AMER' AS carving_geo, 'EAST' AS carving_region, 'SE' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '0016100000NmTVxAAN' AS parent_id, 'EMEA' AS carving_geo, 'DACH' AS carving_region, 'DE1' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '0016100000NmTWTAA3' AS parent_id, 'EMEA' AS carving_geo, 'DACH' AS carving_region, 'DE1' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '0016100000fdsC1AAI' AS parent_id, 'EMEA' AS carving_geo, 'DACH' AS carving_region, 'DE1' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '00161000015O9YnAAK' AS parent_id, 'EMEA' AS carving_geo, 'DACH' AS carving_region, 'DE1' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '00161000015M5IFAA0' AS parent_id, 'EMEA' AS carving_geo, 'DACH' AS carving_region, 'DE1' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '0016100001bNIKmAAO' AS parent_id, 'EMEA' AS carving_geo, 'NEUR' AS carving_region, 'NORNET' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '0016100000AYw37AAD' AS parent_id, 'EMEA' AS carving_geo, 'NEUR' AS carving_region, 'UKI1' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '0016100000KvabXAAR' AS parent_id, 'EMEA' AS carving_geo, 'NEUR' AS carving_region, 'UKI1' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '001PL000005q46OYAQ' AS parent_id, 'EMEA' AS carving_geo, 'SEUR' AS carving_region, 'FR2' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    UNION ALL SELECT '001PL00000MbI15YAF' AS parent_id, 'EMEA' AS carving_geo, 'SEUR' AS carving_region, 'FR2' AS carving_area, 'Large' AS carving_segment, '' AS exception_comment
    --UNION ALL SELECT '' AS parent_id, '' AS carving_geo, '' AS carving_region, '' AS carving_area, '' AS carving_segment, '' AS exception_comment
),

child_accounts AS (
  SELECT 
    f.*,
    f.crm_account_name AS child_name,
    f.child_account_employee_count AS child_emp_count,
    f.parent_industry AS industry,
    f.carving_segment AS segment,
    f.child_account_billingcountrycode AS billing_country_code,
    f.child_account_billingstatecode AS billingstatecode,
    f.child_account_billingcity AS billing_city,
    f.child_account_billingpostalcode AS billing_postal_code,
    f.carving_area AS area, 
    a.type AS account_type,
    CASE 
      WHEN f.child_id = f.parent_id THEN 'Standalone'  
      ELSE 'Child' 
    END AS hierarchy_type,
    icp.f500,
    icp.successful_profile
  FROM fy27_base AS f
  LEFT JOIN account AS a
    ON f.child_id = a.id
  LEFT JOIN icp_f500_accounts AS icp
    ON f.child_id = icp.crm_account_id
  WHERE a.type IN ('Customer', 'Prospect', 'Former Customer', 'Partner')
    OR a.type IS NULL 
),

parent_lam_calc AS (
  SELECT 
    c.parent_id,
    MAX(c.industry) AS parent_industry,
    MAX(c.global_max_emp_count) AS parent_total_emp_count,
    SUM(c.cur_arr) AS parent_total_arr,
    
    -- Use carving_segment from children with PubSec override rule
    CASE
      WHEN SUM(CASE WHEN c.segment = 'PubSec' THEN 1 ELSE 0 END) >= COUNT(*) * 0.75 
        THEN 'PubSec'
      ELSE MAX(CASE WHEN c.segment != 'PubSec' THEN c.segment END)
    END AS calculated_segment
    
  FROM child_accounts AS c
  GROUP BY c.parent_id
),

parent_lam_with_calc AS (
  SELECT 
    p.*,
    dp.median_dev_pct AS dev_pct_used,
    ROUND(p.parent_total_emp_count * dp.median_dev_pct / 100) AS parent_estimated_dev_count,
    LEAST(
      GREATEST(0, 
        ROUND(p.parent_total_emp_count * dp.median_dev_pct / 100 * 780)),
      10000000
    ) AS parent_lam_2_0
  FROM parent_lam_calc AS p
  LEFT JOIN dev_percentages AS dp
    ON p.parent_industry = dp.industry 
    AND p.calculated_segment = dp.segment
),

domestic_parent_regions AS (
  SELECT
    parent_id,
    du_region,
    carving_geo,
    NULL AS carving_region,     
    NULL AS carving_area,      
    NULL AS segment,           
    NULL AS exception_comment, 
    MAX(CASE WHEN cur_arr > 0 THEN 1 ELSE 0 END) AS has_customer,
    COUNT(DISTINCT child_id) AS child_count,
    MAX(child_emp_count) AS domestic_parent_max_emp_count,
    
    MAX(CASE WHEN icp_tier = 'ICP Tier 1' THEN 1 ELSE 0 END) AS has_tier1_icp,
    MAX(CASE WHEN icp_tier IN ('ICP Tier 1', 'ICP Tier 2') THEN 1 ELSE 0 END) AS has_tier2_icp,

    -- Mutually exclusive ICP flags
    MAX(CASE WHEN icp_tier = 'ICP Tier 1' THEN 1 ELSE 0 END) AS is_tier1_icp,
    CASE 
      WHEN MAX(CASE WHEN icp_tier = 'ICP Tier 1' THEN 1 ELSE 0 END) = 0 
       AND MAX(CASE WHEN icp_tier = 'ICP Tier 2' THEN 1 ELSE 0 END) = 1 
      THEN 1 ELSE 0 
    END AS is_tier2_icp,
    CASE 
      WHEN MAX(CASE WHEN icp_tier IN ('ICP Tier 1', 'ICP Tier 2') THEN 1 ELSE 0 END) = 0 
      THEN 1 ELSE 0 
    END AS is_non_icp,

    MAX(CASE WHEN pubsec_type = 'US-PubSec' THEN 1 ELSE 0 END) AS is_us_pubsec,
    MAX(CASE WHEN pubsec_type = 'ROW-PubSec' THEN 1 ELSE 0 END) AS is_row_pubsec,

    SUM(is_pe_investment_sic) AS pe_investment_child_count,
    MAX(is_pe_investment_sic) AS has_pe_investment_sic,

    SUM(cur_arr) AS dp_total_cur_arr,
    SUM(py_cur_arr) AS dp_total_py_cur_arr,
    SUM(py2_cur_arr) AS dp_total_py2_cur_arr,
    SUM(cur_seats) AS dp_total_cur_seats,
    SUM(fy22_arr) AS dp_total_fy22_arr,
    SUM(fy23_arr) AS dp_total_fy23_arr,
    SUM(fy24_arr) AS dp_total_fy24_arr,
    SUM(fy25_arr) AS dp_total_fy25_arr,
    SUM(fy26_arr) AS dp_total_fy26_arr,
    SUM(fy25_seats) AS dp_total_fy25_seats,
    SUM(fy26_seats) AS dp_total_fy26_seats,
    SUM(cur_premium_seats) AS dp_total_cur_premium_seats,
    SUM(cur_ultimate_seats) AS dp_total_cur_ultimate_seats,
    SUM(cur_premium_arr) AS dp_total_cur_premium_arr,
    SUM(cur_ultimate_arr) AS dp_total_cur_ultimate_arr,
    SUM(fy23_net_arr) AS dp_total_fy23_net_arr,
    SUM(fy24_net_arr) AS dp_total_fy24_net_arr,
    SUM(fy25_net_arr) AS dp_total_fy25_net_arr,
    SUM(fy26_net_arr) AS dp_total_fy26_net_arr,
    SUM(fy25_churn_contraction_arr) AS dp_total_fy25_churn_contraction_arr,
    SUM(fy26_churn_contraction_arr) AS dp_total_fy26_churn_contraction_arr,
    SUM(fy26_open_pipe) AS dp_total_fy26_open_pipe,
    SUM(fy27_open_pipe) AS dp_total_fy27_open_pipe,
    SUM(fy25_pipe_gen) AS dp_total_fy25_pipe_gen,
    SUM(fy26_pipe_gen) AS dp_total_fy26_pipe_gen,
    SUM(fy26_atr) AS dp_total_fy26_atr,
    SUM(fy27_atr) AS dp_total_fy27_atr,
    SUM(fy27_sub_atr) AS dp_total_fy27_sub_atr,
    SUM(ttm_net_arr) AS dp_total_ttm_net_arr,
    SUM(duo_arr) AS dp_total_duo_arr
  FROM (
    SELECT * FROM child_accounts
    WHERE NOT (
      du_region = 'DACH' 
      AND cur_ultimate_seats IN (800000)
    )
    AND parent_id NOT IN (SELECT parent_id FROM no_split_parent_exceptions)
  ) AS filtered_child_accounts
  WHERE du_region IS NOT NULL
  GROUP BY parent_id, du_region, carving_geo
),

no_split_parent_aggregation AS (
  SELECT
    c.parent_id,
    nse.carving_geo AS du_region,  -- Use exception carving_geo as du_region
    nse.carving_geo,
    nse.carving_region,
    nse.carving_area,
    nse.carving_segment AS segment,
    nse.exception_comment,
    MAX(CASE WHEN c.cur_arr > 0 THEN 1 ELSE 0 END) AS has_customer,
    COUNT(DISTINCT c.child_id) AS child_count,
    MAX(c.global_max_emp_count) AS domestic_parent_max_emp_count,
    MAX(CASE WHEN c.icp_tier = 'ICP Tier 1' THEN 1 ELSE 0 END) AS has_tier1_icp,
    MAX(CASE WHEN c.icp_tier IN ('ICP Tier 1', 'ICP Tier 2') THEN 1 ELSE 0 END) AS has_tier2_icp,
  
    -- Mutually exclusive ICP flags
    MAX(CASE WHEN c.icp_tier = 'ICP Tier 1' THEN 1 ELSE 0 END) AS is_tier1_icp,
    CASE 
      WHEN MAX(CASE WHEN c.icp_tier = 'ICP Tier 1' THEN 1 ELSE 0 END) = 0 
       AND MAX(CASE WHEN c.icp_tier = 'ICP Tier 2' THEN 1 ELSE 0 END) = 1 
      THEN 1 ELSE 0 
    END AS is_tier2_icp,
    CASE 
      WHEN MAX(CASE WHEN c.icp_tier IN ('ICP Tier 1', 'ICP Tier 2') THEN 1 ELSE 0 END) = 0 
      THEN 1 ELSE 0 
    END AS is_non_icp,
    MAX(CASE WHEN c.pubsec_type = 'US-PubSec' THEN 1 ELSE 0 END) AS is_us_pubsec,
    MAX(CASE WHEN c.pubsec_type = 'ROW-PubSec' THEN 1 ELSE 0 END) AS is_row_pubsec,

    SUM(c.is_pe_investment_sic) AS pe_investment_child_count,
    MAX(c.is_pe_investment_sic) AS has_pe_investment_sic,

    SUM(c.cur_arr) AS dp_total_cur_arr,
    SUM(c.py_cur_arr) AS dp_total_py_cur_arr,
    SUM(c.py2_cur_arr) AS dp_total_py2_cur_arr,
    SUM(c.cur_seats) AS dp_total_cur_seats,
    SUM(c.fy22_arr) AS dp_total_fy22_arr,
    SUM(c.fy23_arr) AS dp_total_fy23_arr,
    SUM(c.fy24_arr) AS dp_total_fy24_arr,
    SUM(c.fy25_arr) AS dp_total_fy25_arr,
    SUM(c.fy26_arr) AS dp_total_fy26_arr,
    SUM(c.fy25_seats) AS dp_total_fy25_seats,
    SUM(c.fy26_seats) AS dp_total_fy26_seats,
    SUM(c.cur_premium_seats) AS dp_total_cur_premium_seats,
    SUM(c.cur_ultimate_seats) AS dp_total_cur_ultimate_seats,
    SUM(c.cur_premium_arr) AS dp_total_cur_premium_arr,
    SUM(c.cur_ultimate_arr) AS dp_total_cur_ultimate_arr,
    SUM(c.fy23_net_arr) AS dp_total_fy23_net_arr,
    SUM(c.fy24_net_arr) AS dp_total_fy24_net_arr,
    SUM(c.fy25_net_arr) AS dp_total_fy25_net_arr,
    SUM(c.fy26_net_arr) AS dp_total_fy26_net_arr,
    SUM(c.fy25_churn_contraction_arr) AS dp_total_fy25_churn_contraction_arr,
    SUM(c.fy26_churn_contraction_arr) AS dp_total_fy26_churn_contraction_arr,
    SUM(c.fy26_open_pipe) AS dp_total_fy26_open_pipe,
    SUM(c.fy27_open_pipe) AS dp_total_fy27_open_pipe,
    SUM(c.fy25_pipe_gen) AS dp_total_fy25_pipe_gen,
    SUM(c.fy26_pipe_gen) AS dp_total_fy26_pipe_gen,
    SUM(c.fy26_atr) AS dp_total_fy26_atr,
    SUM(c.fy27_atr) AS dp_total_fy27_atr,
    SUM(c.fy27_sub_atr) AS dp_total_fy27_sub_atr,
    SUM(c.ttm_net_arr) AS dp_total_ttm_net_arr,
    SUM(c.duo_arr) AS dp_total_duo_arr
  FROM child_accounts c
  INNER JOIN no_split_parent_exceptions nse
    ON c.parent_id = nse.parent_id
  GROUP BY c.parent_id, nse.carving_geo, nse.carving_region, nse.carving_area, nse.carving_segment, nse.exception_comment

),

valid_domestic_parents AS (
  SELECT 
    *
  FROM domestic_parent_regions
  WHERE has_customer = 1 OR (has_customer = 0 AND child_count >= 0)
  
  UNION ALL
  SELECT * FROM no_split_parent_aggregation
),

domestic_parent_totals AS (
  SELECT 
    parent_id,
    SUM(domestic_parent_max_emp_count) AS sum_of_domestic_parent_max_emp_counts,
    COUNT(*) AS number_of_domestic_parents,
    SUM(dp_total_cur_arr) AS upa_carr
  FROM valid_domestic_parents
  GROUP BY parent_id
),

domestic_parent_representative AS (
  SELECT 
    c.parent_id,
    c.du_region,
    c.carving_geo,
    c.carving_region,
    c.area,
    c.segment,
    c.child_name,
    c.crm_account_owner_geo,           
    c.crm_account_owner_region,        
    c.crm_account_owner_area,         
    c.crm_account_owner_user_segment,
    c.global_ultimate_parent_account_name,
    c.current_global_account_owner_name,
    c.global_ultimate_billingcountrycode,
    c.global_ultimate_billingstatecode,
    c.global_ultimate_billingcity,
    c.global_ultimate_billingpostalcode,
    c.lam_dev_count_parent,
    c.lam_dev_count_child,
    c.billing_country_code,
    c.billingstatecode,
    c.billing_city,
    c.billing_postal_code,
    ROW_NUMBER() OVER (
      PARTITION BY c.parent_id, c.du_region, c.carving_geo 
      ORDER BY 
        c.cur_arr DESC,
        c.child_emp_count DESC,
        c.child_id 
    ) AS rn
  FROM child_accounts AS c
  WHERE c.du_region IS NOT NULL
    AND c.parent_id NOT IN (SELECT parent_id FROM no_split_parent_exceptions)
),

domestic_parent_attributes AS (
  SELECT 
    parent_id,
    du_region,
    carving_geo,
    carving_region,
    area AS carving_area,
    segment,
    child_name AS domestic_parent_account_name,
    crm_account_owner_geo,           
    crm_account_owner_region,        
    crm_account_owner_area,         
    crm_account_owner_user_segment,
    global_ultimate_parent_account_name,
    current_global_account_owner_name,
    global_ultimate_billingcountrycode AS global_parent_country,
    global_ultimate_billingstatecode AS global_parent_state,
    global_ultimate_billingcity AS global_parent_city,
    global_ultimate_billingpostalcode AS global_parent_zip,
    lam_dev_count_parent AS global_lam_dev_count,
    lam_dev_count_child AS domestic_lam_dev_count,
    billing_country_code AS domestic_parent_country,
    billingstatecode AS domestic_parent_state,
    billing_city AS domestic_parent_city,
    billing_postal_code AS domestic_parent_zip
  FROM domestic_parent_representative
  WHERE rn = 1  
),

no_split_parent_highest_arr_child AS (
  SELECT 
    c.parent_id,
    c.child_name,
    c.crm_account_owner_geo,
    c.crm_account_owner_region,
    c.crm_account_owner_area,
    c.crm_account_owner_user_segment,
    c.global_ultimate_parent_account_name,
    c.current_global_account_owner_name,
    c.global_ultimate_billingcountrycode,
    c.global_ultimate_billingstatecode,
    c.global_ultimate_billingcity,
    c.global_ultimate_billingpostalcode,
    c.lam_dev_count_parent,
    ROW_NUMBER() OVER (
      PARTITION BY c.parent_id 
      ORDER BY c.cur_arr DESC, c.child_emp_count DESC, c.child_id
    ) AS rn
  FROM child_accounts c
  INNER JOIN no_split_parent_exceptions nse
    ON c.parent_id = nse.parent_id
),

no_split_parent_attributes AS (
  SELECT 
    nse.parent_id,
    nse.carving_geo AS du_region,
    nse.carving_geo,
    nse.carving_region,
    nse.carving_area AS carving_area,
    nse.carving_segment AS segment,
    h.child_name AS domestic_parent_account_name,
    h.crm_account_owner_geo,
    h.crm_account_owner_region,
    h.crm_account_owner_area,
    h.crm_account_owner_user_segment,
    h.global_ultimate_parent_account_name,
    h.current_global_account_owner_name,
    h.global_ultimate_billingcountrycode AS global_parent_country,
    h.global_ultimate_billingstatecode AS global_parent_state,
    h.global_ultimate_billingcity AS global_parent_city,
    h.global_ultimate_billingpostalcode AS global_parent_zip,
    h.lam_dev_count_parent AS global_lam_dev_count,
    h.lam_dev_count_parent AS domestic_lam_dev_count,
    h.global_ultimate_billingcountrycode AS domestic_parent_country,
    h.global_ultimate_billingstatecode AS domestic_parent_state,
    h.global_ultimate_billingcity AS domestic_parent_city,
    h.global_ultimate_billingpostalcode AS domestic_parent_zip
  FROM no_split_parent_exceptions nse
  LEFT JOIN no_split_parent_highest_arr_child h
    ON nse.parent_id = h.parent_id
    AND h.rn = 1
),

all_domestic_parent_attributes AS (
  SELECT * FROM domestic_parent_attributes

  UNION ALL
  SELECT * FROM no_split_parent_attributes
),

domestic_parent_details AS (
  SELECT 
    vdp.* EXCLUDE (carving_region, carving_area, segment, exception_comment),  
    COALESCE(vdp.carving_region, dpa.carving_region) AS carving_region,  
    COALESCE(vdp.carving_area, dpa.carving_area) AS carving_area,        
    COALESCE(vdp.segment, dpa.segment) AS segment,  
    dpa.crm_account_owner_geo,           
    dpa.crm_account_owner_region,       
    dpa.crm_account_owner_area,          
    dpa.crm_account_owner_user_segment,
    dpa.global_ultimate_parent_account_name,
    dpa.current_global_account_owner_name,
    dpa.domestic_parent_account_name,
    dpa.global_parent_country,
    dpa.global_parent_state,
    dpa.global_parent_city,
    dpa.global_parent_zip,
    dpa.global_lam_dev_count,
    dpa.domestic_lam_dev_count,
    dpa.domestic_parent_country,
    dpa.domestic_parent_state,
    dpa.domestic_parent_city,
    dpa.domestic_parent_zip,
    plc.parent_industry,
    plc.parent_lam_2_0,
    dpt.sum_of_domestic_parent_max_emp_counts,
    dpt.number_of_domestic_parents,
    dpt.upa_carr,
    GREATEST(0, plc.parent_lam_2_0 - dpt.upa_carr) AS global_remaining_lam,
    ROUND(plc.parent_lam_2_0 * vdp.domestic_parent_max_emp_count / 
          NULLIF(dpt.sum_of_domestic_parent_max_emp_counts, 0), 2) AS distributed_total_lam_by_dpa,
    ROUND(GREATEST(0, plc.parent_lam_2_0 - dpt.upa_carr) * vdp.domestic_parent_max_emp_count / 
          NULLIF(dpt.sum_of_domestic_parent_max_emp_counts, 0), 2) AS domestic_parent_remaining_lam
  FROM valid_domestic_parents AS vdp
  LEFT JOIN all_domestic_parent_attributes AS dpa
    ON vdp.parent_id = dpa.parent_id
    AND vdp.du_region = dpa.du_region
    AND vdp.carving_geo = dpa.carving_geo
  LEFT JOIN parent_lam_with_calc AS plc
    ON vdp.parent_id = plc.parent_id
  LEFT JOIN domestic_parent_totals AS dpt
    ON vdp.parent_id = dpt.parent_id
)

SELECT 
  parent_id AS global_ultimate_parent_account_id,
  CONCAT(du_region, '_', parent_id) AS domestic_id,
  global_ultimate_parent_account_name,
  domestic_parent_account_name,
  parent_industry,
  current_global_account_owner_name AS current_global_owner,
  du_region,

  global_parent_country,
  global_parent_state,
  global_parent_city,
  global_parent_zip,

  domestic_parent_country,
  domestic_parent_state,
  domestic_parent_city,
  domestic_parent_zip,

  crm_account_owner_geo AS current_owner_geo,
  crm_account_owner_region AS current_owner_region,
  crm_account_owner_area AS current_owner_area,
  crm_account_owner_user_segment AS current_owner_segment,

  carving_geo,
  carving_region,
  carving_area,
  segment AS carving_segment,

  parent_lam_2_0 AS global_parent_lam,
  upa_carr,
  global_remaining_lam,
  global_lam_dev_count,
  domestic_lam_dev_count,
  distributed_total_lam_by_dpa,
  domestic_parent_remaining_lam,
  CASE WHEN has_customer = 1 THEN domestic_parent_remaining_lam ELSE 0 END AS domestic_customer_remaining_lam,
  CASE WHEN has_customer = 0 THEN domestic_parent_remaining_lam ELSE 0 END AS domestic_prospect_remaining_lam,
  
  CASE WHEN has_customer = 1 THEN 'Customer' ELSE 'Prospect' END AS dpa_type,
  CASE WHEN has_customer = 1 THEN 1 ELSE 0 END AS is_customer,
  CASE WHEN has_customer = 0 THEN 1 ELSE 0 END AS is_prospect,

  is_us_pubsec,
  is_row_pubsec,

  child_count,
  domestic_parent_max_emp_count,

  is_tier1_icp,
  is_tier2_icp,
  is_non_icp,

  has_tier1_icp,
  has_tier2_icp,

  CASE 
    WHEN dp_total_cur_arr >= 500000 THEN 'High ARR'
    WHEN dp_total_cur_arr >= 100000 THEN 'Med ARR'
    WHEN dp_total_cur_arr > 0 THEN 'Low ARR'
    ELSE 'No ARR'
  END AS arr_classification,

CASE 
  WHEN domestic_parent_remaining_lam >= 400000 THEN 'High LAM'
  WHEN domestic_parent_remaining_lam >= 100000 
    AND COALESCE((dp_total_cur_arr / NULLIF(dp_total_cur_arr + domestic_parent_remaining_lam, 0)) * 100, 100) < 35 
    THEN 'High LAM'
  WHEN domestic_parent_remaining_lam > 0 THEN 'Low LAM'
  ELSE 'No LAM'
END AS lam_classification,

CASE 
  WHEN has_customer = 0 THEN NULL  -- Only for customers
  WHEN dp_total_cur_arr >= 500000 THEN 'Gold'
  WHEN dp_total_cur_arr >= 100000 AND domestic_parent_remaining_lam >= 400000 THEN 'Gold'
  WHEN dp_total_cur_arr >= 100000 AND domestic_parent_remaining_lam >= 100000 
    AND COALESCE((dp_total_cur_arr / NULLIF(dp_total_cur_arr + domestic_parent_remaining_lam, 0)) * 100, 100) < 35 
    THEN 'Gold'
  WHEN dp_total_cur_arr >= 100000 THEN 'Silver'
  WHEN dp_total_cur_arr > 0 AND (domestic_parent_remaining_lam >= 400000 
    OR (domestic_parent_remaining_lam >= 100000 AND COALESCE((dp_total_cur_arr / NULLIF(dp_total_cur_arr + domestic_parent_remaining_lam, 0)) * 100, 100) < 35))
    THEN 'Silver'
  WHEN dp_total_cur_arr = 0 AND (domestic_parent_remaining_lam >= 400000 
    OR (domestic_parent_remaining_lam >= 100000 AND COALESCE((dp_total_cur_arr / NULLIF(dp_total_cur_arr + domestic_parent_remaining_lam, 0)) * 100, 100) < 35))
    THEN 'Silver'
  WHEN dp_total_cur_arr > 0 THEN 'Bronze'
  WHEN dp_total_cur_arr = 0 THEN 'Bronze'
  ELSE 'Unclassified'
END AS account_profile,

CASE 
  WHEN segment = 'PubSec' THEN 'PubSec'
  WHEN has_customer = 0 THEN NULL  -- Only recommend for customers
  WHEN segment = 'Large' AND account_profile IN ('Gold', 'Silver') THEN 'Large'
  WHEN segment = 'Large' AND account_profile = 'Bronze' THEN 'Mid-Market'
  WHEN segment = 'Mid-Market' AND account_profile = 'Gold' THEN 'Large'
  WHEN segment = 'Mid-Market' AND account_profile = 'Silver' THEN 'Mid-Market'
  WHEN segment = 'Mid-Market' AND account_profile = 'Bronze' THEN 'SMB'
  WHEN segment = 'SMB' THEN 'SMB'
  ELSE segment  
END AS recommended_segment,

CASE 
  WHEN segment = 'PubSec' THEN 0
  WHEN has_customer = 0 THEN 0
  WHEN segment = 'Large' AND account_profile = 'Bronze' THEN 1
  WHEN segment = 'Mid-Market' AND account_profile = 'Gold' THEN 1
  WHEN segment = 'Mid-Market' AND account_profile = 'Bronze' THEN 1
  ELSE 0
END AS segment_change_recommended,

  dp_total_cur_arr AS carr,
  dp_total_py_cur_arr AS py_carr,
  dp_total_py2_cur_arr AS py2_carr,
  dp_total_cur_premium_arr AS premium_arr,
  dp_total_cur_ultimate_arr AS ultimate_arr,
  dp_total_duo_arr AS duo_arr,
  CASE 
    WHEN (dp_total_cur_arr + domestic_parent_remaining_lam) > 0 
    THEN ROUND((dp_total_cur_arr / (dp_total_cur_arr + domestic_parent_remaining_lam)) * 100, 2) 
  END AS penetration_pct,

  dp_total_cur_seats AS total_cur_seats,
  dp_total_fy25_seats AS total_fy25_seats,
  dp_total_fy26_seats AS total_fy26_seats,
  dp_total_cur_premium_seats AS total_cur_premium_seats,
  dp_total_cur_ultimate_seats AS total_cur_ultimate_seats,

  dp_total_fy22_arr AS total_fy22_arr,
  dp_total_fy23_arr AS total_fy23_arr,
  dp_total_fy24_arr AS total_fy24_arr,
  dp_total_fy25_arr AS total_fy25_arr,
  dp_total_fy26_arr AS total_fy26_arr,

  dp_total_fy23_net_arr AS total_fy23_net_arr,
  dp_total_fy24_net_arr AS total_fy24_net_arr,
  dp_total_fy25_net_arr AS total_fy25_net_arr,
  dp_total_fy26_net_arr AS total_fy26_net_arr,
  dp_total_ttm_net_arr AS total_ttm_net_arr,

  dp_total_fy25_churn_contraction_arr AS total_fy25_churn_contraction_arr,
  dp_total_fy26_churn_contraction_arr AS total_fy26_churn_contraction_arr,

  dp_total_fy26_open_pipe AS total_fy26_open_pipe,
  dp_total_fy27_open_pipe AS total_fy27_open_pipe,
  dp_total_fy25_pipe_gen AS total_fy25_pipe_gen,
  dp_total_fy26_pipe_gen AS total_fy26_pipe_gen,

  dp_total_fy26_atr AS total_fy26_atr,
  dp_total_fy27_atr AS total_fy27_atr,
  dp_total_fy27_sub_atr AS total_fy27_sub_atr,

  sum_of_domestic_parent_max_emp_counts AS parent_total_emp_across_dpas,
  number_of_domestic_parents AS parent_dpa_count,
  pe_investment_child_count,
  has_pe_investment_sic
  
FROM domestic_parent_details
ORDER BY 
  domestic_parent_remaining_lam DESC,
  parent_id,
  du_region,
  carving_geo