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
    lam_dev_count_parent,
    lam_dev_count_child
  FROM rpt_fy27_planning_account_data
  WHERE (du_region != 'JIHU' OR du_region IS NULL)
    AND carving_segment NOT IN ('JIHU')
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
    
    CASE
      WHEN SUM(CASE WHEN c.segment = 'PubSec' THEN 1 ELSE 0 END) >= COUNT(*) * 0.75 
        THEN 'PubSec'
      WHEN MAX(c.global_max_emp_count) IS NULL THEN NULL
      WHEN MAX(c.global_max_emp_count) > 4000 THEN 'Large'
      WHEN MAX(c.global_max_emp_count) > 250 THEN 'Mid-Market'
      ELSE 'SMB'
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
        ROUND(p.parent_total_emp_count * dp.median_dev_pct / 100 * 780) - COALESCE(p.parent_total_arr, 0)
      ),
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
    MAX(CASE WHEN cur_arr > 0 THEN 1 ELSE 0 END) AS has_customer,
    COUNT(DISTINCT child_id) AS child_count,
    MAX(child_emp_count) AS domestic_parent_max_emp_count,
    MAX(CASE 
      WHEN (COALESCE(successful_profile, 0) = 1 OR COALESCE(f500, 0) = 1 OR COALESCE(target_industry, 0) = 1) AND COALESCE(high_ptp, 0) = 1 THEN 1 
      ELSE 0 
    END) AS has_tier1_icp,
    MAX(CASE 
      WHEN (COALESCE(successful_profile, 0) = 1 OR COALESCE(f500, 0) = 1 OR COALESCE(target_industry, 0) = 1) OR COALESCE(high_ptp, 0) = 1 THEN 1 
      ELSE 0 
    END) AS has_tier2_icp,
    MAX(CASE WHEN pubsec_type = 'US-PubSec' THEN 1 ELSE 0 END) AS is_us_pubsec,
    MAX(CASE WHEN pubsec_type = 'ROW-PubSec' THEN 1 ELSE 0 END) AS is_row_pubsec,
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
  ) AS filtered_child_accounts
  WHERE du_region IS NOT NULL
  GROUP BY parent_id, du_region, carving_geo
),

valid_domestic_parents AS (
  SELECT 
    *
  FROM domestic_parent_regions
  WHERE has_customer = 1 OR (has_customer = 0 AND child_count >= 0)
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
),

domestic_parent_attributes AS (
  SELECT 
    parent_id,
    du_region,
    carving_geo,
    carving_region,
    area AS carving_area,
    segment,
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

domestic_parent_details AS (
  SELECT 
    vdp.*,
    dpa.carving_area,
    dpa.carving_region,
    dpa.segment,
    dpa.crm_account_owner_geo,           
    dpa.crm_account_owner_region,       
    dpa.crm_account_owner_area,          
    dpa.crm_account_owner_user_segment,
    dpa.global_ultimate_parent_account_name,
    dpa.current_global_account_owner_name,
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
  LEFT JOIN domestic_parent_attributes AS dpa
    ON vdp.parent_id = dpa.parent_id
    AND vdp.du_region = dpa.du_region
    AND vdp.carving_geo = dpa.carving_geo
  LEFT JOIN parent_lam_with_calc AS plc
    ON vdp.parent_id = plc.parent_id
  LEFT JOIN domestic_parent_totals AS dpt
    ON vdp.parent_id = dpt.parent_id
)

SELECT 
  parent_id,
  global_ultimate_parent_account_name AS parent_account_name,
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

  has_tier1_icp,
  has_tier2_icp,

  CASE 
    WHEN has_customer = 1 
      AND (
        (segment = 'Large' AND domestic_parent_remaining_lam >= 400000 AND (dp_total_cur_arr / NULLIF(dp_total_cur_arr + domestic_parent_remaining_lam, 0)) < 0.35)
        OR (segment = 'Mid-Market' AND domestic_parent_remaining_lam >= 100000 AND (dp_total_cur_arr / NULLIF(dp_total_cur_arr + domestic_parent_remaining_lam, 0)) < 0.35)
      )
    THEN 'High LAM Customer'
    WHEN has_customer = 1 
    THEN 'Low LAM Customer'
    ELSE NULL
  END AS lam_classification,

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
  number_of_domestic_parents AS parent_dpa_count
  
FROM domestic_parent_details
ORDER BY 
  domestic_parent_remaining_lam DESC,
  parent_id,
  du_region,
  carving_geo