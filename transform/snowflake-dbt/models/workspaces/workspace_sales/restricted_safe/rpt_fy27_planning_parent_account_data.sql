WITH dev_percentages_raw AS (
  SELECT 
    subq.Parent_LAM_Industry_Acct_Heirarchy__c as industry,
    subq.PARENT_CRM_ACCOUNT_SALES_SEGMENT as segment,
    ROUND(MEDIAN(subq.Parent_LAM_Max_Decision_Makers_LinkedIn__c * 100.0 / 
                 subq.PARENT_CRM_ACCOUNT_MAX_FAMILY_EMPLOYEE), 2) as median_dev_pct
  FROM (
    SELECT DISTINCT
      l.ParentId,
      l.Parent_LAM_Industry_Acct_Heirarchy__c,
      s.PARENT_CRM_ACCOUNT_SALES_SEGMENT,
      l.Parent_LAM_Max_Decision_Makers_LinkedIn__c,
      s.PARENT_CRM_ACCOUNT_MAX_FAMILY_EMPLOYEE
    FROM RAW.SALESFORCE_V2_STITCH.ACCOUNT l
    INNER JOIN PROD.RESTRICTED_SAFE_COMMON.DIM_CRM_ACCOUNT_DAILY_SNAPSHOT s
      ON l.ID = s.DIM_CRM_ACCOUNT_ID  
    WHERE s.SNAPSHOT_DATE = '2024-05-24'
      AND s.PARENT_CRM_ACCOUNT_MAX_FAMILY_EMPLOYEE > 0
      AND l.Parent_LAM_Max_Decision_Makers_LinkedIn__c > 0
      AND l.Parent_LAM_Max_Decision_Makers_LinkedIn__c < s.PARENT_CRM_ACCOUNT_MAX_FAMILY_EMPLOYEE
      AND s.PARENT_CRM_ACCOUNT_SALES_SEGMENT IN ('Mid-Market', 'Large', 'SMB', 'PubSec')
      AND l.ParentId IS NOT NULL
      AND l.Parent_LAM_Industry_Acct_Heirarchy__c IS NOT NULL
  ) subq
  GROUP BY subq.Parent_LAM_Industry_Acct_Heirarchy__c, subq.PARENT_CRM_ACCOUNT_SALES_SEGMENT
),

dev_percentages AS (
  SELECT 
    raw.industry,
    raw.segment,
    CASE 
      WHEN raw.segment = 'PubSec' THEN 5.82
      WHEN raw.segment = 'SMB' THEN COALESCE(mm.median_dev_pct, raw.median_dev_pct)
      ELSE raw.median_dev_pct
    END as median_dev_pct
  FROM dev_percentages_raw raw
  LEFT JOIN dev_percentages_raw mm
    ON raw.industry = mm.industry
    AND mm.segment = 'Mid-Market'
    AND raw.segment = 'SMB'  
),

fy27_base AS (
  SELECT 
    dim_crm_account_id as child_id,
    CRM_ACCOUNT_NAME,
    global_ultimate_parent_account_id as parent_id,
    final_geo,
    du_region,
    PARENT_INDUSTRY,
    CARVING_AREA,
    CARVING_SEGMENT,
    CHILD_ACCOUNT_BILLINGCOUNTRYCODE,
    CHILD_ACCOUNT_BILLINGSTATECODE,
    CHILD_ACCOUNT_EMPLOYEE_COUNT,  
    GLOBAL_MAX_EMP_COUNT,
    CARVING_GEO,
	  CARVING_REGION,
    CRM_ACCOUNT_OWNER_GEO,          
    CRM_ACCOUNT_OWNER_REGION,        
    CRM_ACCOUNT_OWNER_USER_SEGMENT,  
    CRM_ACCOUNT_OWNER_AREA,
    cur_arr,
    TARGET_INDUSTRY,
    HIGH_PTP,
    PY_CUR_ARR,
    PY2_CUR_ARR,
    CUR_SEATS,
    FY22_ARR,
    FY23_ARR,
    FY24_ARR,
    FY25_ARR,
    FY26_ARR,
    FY25_SEATS,
    FY26_SEATS,
    CUR_PREMIUM_SEATS,
    CUR_ULTIMATE_SEATS,
    FY23_NET_ARR,
    FY24_NET_ARR,
    FY25_NET_ARR,
    FY26_NET_ARR,
    FY25_CHURN_CONTRACTION_ARR,
    FY26_CHURN_CONTRACTION_ARR,
    FY26_OPEN_PIPE,
    FY27_OPEN_PIPE,
    FY25_PIPE_GEN,
    FY26_PIPE_GEN,
    FY26_ATR,
    FY27_ATR,
    TTM_NET_ARR
  FROM restricted_safe_workspace_sales.rpt_fy27_planning_account_data
  WHERE (du_region != 'JIHU' OR du_region IS NULL)
    AND CARVING_SEGMENT NOT IN ('JIHU')
),

child_accounts AS (
  SELECT 
    f.*,
    f.CRM_ACCOUNT_NAME as child_name,
    f.CHILD_ACCOUNT_EMPLOYEE_COUNT as child_emp_count,
    f.PARENT_INDUSTRY as industry,
    f.CARVING_SEGMENT as segment,
    f.CHILD_ACCOUNT_BILLINGCOUNTRYCODE AS billing_country_code,
    f.CHILD_ACCOUNT_BILLINGSTATECODE as billingstatecode,
    f.CARVING_AREA as area, 
    a.TYPE as account_type,
    CASE 
      WHEN f.child_id = f.parent_id THEN 'Standalone'  
      ELSE 'Child' 
    END as hierarchy_type,
    icp.F500,
    icp.SUCCESSFUL_PROFILE
  FROM fy27_base f
  LEFT JOIN RAW.SALESFORCE_V2_STITCH.ACCOUNT a
    ON f.child_id = a.ID
  LEFT JOIN boneyard.icp_f500_accounts icp
    ON f.child_id = icp.crm_account_id
  WHERE a.TYPE IN ('Customer', 'Prospect', 'Former Customer', 'Partner')
    OR a.TYPE IS NULL 
),

parent_lam_calc AS (
  SELECT 
    c.parent_id,
    MAX(c.industry) as parent_industry,
    MAX(c.GLOBAL_MAX_EMP_COUNT) as parent_total_emp_count,
    SUM(c.cur_arr) as parent_total_arr,
    
    CASE
      WHEN SUM(CASE WHEN c.segment = 'PubSec' THEN 1 ELSE 0 END) >= COUNT(*) * 0.75 
        THEN 'PubSec'
      WHEN MAX(c.GLOBAL_MAX_EMP_COUNT) IS NULL THEN NULL
      WHEN MAX(c.GLOBAL_MAX_EMP_COUNT) > 4000 THEN 'Large'
      WHEN MAX(c.GLOBAL_MAX_EMP_COUNT) > 250 THEN 'Mid-Market'
      ELSE 'SMB'
    END as calculated_segment
    
  FROM child_accounts c
  GROUP BY c.parent_id
),

parent_lam_with_calc AS (
  SELECT 
    p.*,
    dp.median_dev_pct as dev_pct_used,
    ROUND(p.parent_total_emp_count * dp.median_dev_pct / 100) as parent_estimated_dev_count,
    LEAST(
      GREATEST(0, 
        ROUND(p.parent_total_emp_count * dp.median_dev_pct / 100 * 780) - COALESCE(p.parent_total_arr, 0)
      ),
      10000000
    ) as parent_lam_2_0
  FROM parent_lam_calc p
  LEFT JOIN dev_percentages dp
    ON p.parent_industry = dp.industry 
    AND p.calculated_segment = dp.segment
),


domestic_parent_regions AS (
  SELECT
    parent_id,
    du_region,
    carving_geo,
    MAX(CASE WHEN cur_arr > 0 THEN 1 ELSE 0 END) as has_customer,
    COUNT(DISTINCT child_id) as child_count,
    MAX(child_emp_count) as domestic_parent_max_emp_count,
    MAX(CASE 
      WHEN (COALESCE(SUCCESSFUL_PROFILE, 0) = 1 OR COALESCE(F500, 0) = 1 OR COALESCE(TARGET_INDUSTRY, 0) = 1) AND COALESCE(HIGH_PTP, 0) = 1 THEN 1 
      ELSE 0 
    END) as has_tier1_icp,
    MAX(CASE 
      WHEN (COALESCE(SUCCESSFUL_PROFILE, 0) = 1 OR COALESCE(F500, 0) = 1 OR COALESCE(TARGET_INDUSTRY, 0) = 1) OR COALESCE(HIGH_PTP, 0) = 1 THEN 1 
      ELSE 0 
    END) as has_tier2_icp,
    SUM(cur_arr) as dp_total_cur_arr,
    SUM(PY_CUR_ARR) as dp_total_py_cur_arr,
    SUM(PY2_CUR_ARR) as dp_total_py2_cur_arr,
    SUM(CUR_SEATS) as dp_total_cur_seats,
    SUM(FY22_ARR) as dp_total_fy22_arr,
    SUM(FY23_ARR) as dp_total_fy23_arr,
    SUM(FY24_ARR) as dp_total_fy24_arr,
    SUM(FY25_ARR) as dp_total_fy25_arr,
    SUM(FY26_ARR) as dp_total_fy26_arr,
    SUM(FY25_SEATS) as dp_total_fy25_seats,
    SUM(FY26_SEATS) as dp_total_fy26_seats,
    SUM(CUR_PREMIUM_SEATS) as dp_total_cur_premium_seats,
    SUM(CUR_ULTIMATE_SEATS) as dp_total_cur_ultimate_seats,
    SUM(FY23_NET_ARR) as dp_total_fy23_net_arr,
    SUM(FY24_NET_ARR) as dp_total_fy24_net_arr,
    SUM(FY25_NET_ARR) as dp_total_fy25_net_arr,
    SUM(FY26_NET_ARR) as dp_total_fy26_net_arr,
    SUM(FY25_CHURN_CONTRACTION_ARR) as dp_total_fy25_churn_contraction_arr,
    SUM(FY26_CHURN_CONTRACTION_ARR) as dp_total_fy26_churn_contraction_arr,
    SUM(FY26_OPEN_PIPE) as dp_total_fy26_open_pipe,
    SUM(FY27_OPEN_PIPE) as dp_total_fy27_open_pipe,
    SUM(FY25_PIPE_GEN) as dp_total_fy25_pipe_gen,
    SUM(FY26_PIPE_GEN) as dp_total_fy26_pipe_gen,
    SUM(FY26_ATR) as dp_total_fy26_atr,
    SUM(FY27_ATR) as dp_total_fy27_atr,
    SUM(TTM_NET_ARR) as dp_total_ttm_net_arr
  FROM (
    SELECT * FROM child_accounts
    WHERE NOT (
      du_region = 'DACH' 
      AND CUR_ULTIMATE_SEATS IN (800000)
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
    SUM(domestic_parent_max_emp_count) as sum_of_domestic_parent_max_emp_counts,
    COUNT(*) as number_of_domestic_parents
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
    c.CRM_ACCOUNT_OWNER_GEO,           
    c.CRM_ACCOUNT_OWNER_REGION,        
    c.CRM_ACCOUNT_OWNER_AREA,         
    c.CRM_ACCOUNT_OWNER_USER_SEGMENT,
    ROW_NUMBER() OVER (
      PARTITION BY c.parent_id, c.du_region, c.carving_geo 
      ORDER BY 
        c.cur_arr DESC,
        c.child_emp_count DESC,
        c.child_id 
    ) as rn
  FROM child_accounts c
  WHERE c.du_region IS NOT NULL
),

domestic_parent_attributes AS (
  SELECT 
    parent_id,
    du_region,
    carving_geo,
    carving_region,
    area as carving_area,
    segment,
    CRM_ACCOUNT_OWNER_GEO,           
    CRM_ACCOUNT_OWNER_REGION,        
    CRM_ACCOUNT_OWNER_AREA,         
    CRM_ACCOUNT_OWNER_USER_SEGMENT,
  FROM domestic_parent_representative
  WHERE rn = 1  
),

domestic_parent_details AS (
  SELECT 
    vdp.*,
    dpa.carving_area,
    dpa.carving_region,
    dpa.segment,
    dpa.CRM_ACCOUNT_OWNER_GEO,           
    dpa.CRM_ACCOUNT_OWNER_REGION,       
    dpa.CRM_ACCOUNT_OWNER_AREA,          
    dpa.CRM_ACCOUNT_OWNER_USER_SEGMENT,  
    plc.parent_lam_2_0,
    dpt.sum_of_domestic_parent_max_emp_counts,
    dpt.number_of_domestic_parents,
    ROUND(plc.parent_lam_2_0 * vdp.domestic_parent_max_emp_count / 
          NULLIF(dpt.sum_of_domestic_parent_max_emp_counts, 0), 2) as parent_lam_distributed
  FROM valid_domestic_parents vdp
  LEFT JOIN domestic_parent_attributes dpa
    ON vdp.parent_id = dpa.parent_id
    AND vdp.du_region = dpa.du_region
    AND vdp.carving_geo = dpa.carving_geo
  LEFT JOIN parent_lam_with_calc plc
    ON vdp.parent_id = plc.parent_id
  LEFT JOIN domestic_parent_totals dpt
    ON vdp.parent_id = dpt.parent_id
)

SELECT 
  parent_id,
  du_region,


  CRM_ACCOUNT_OWNER_GEO as current_owner_geo,
  CRM_ACCOUNT_OWNER_REGION as current_owner_region,
  CRM_ACCOUNT_OWNER_AREA as current_owner_area,
  CRM_ACCOUNT_OWNER_USER_SEGMENT as current_owner_segment,

  carving_geo,
  carving_region,
  carving_area,
  segment as carving_segment,

  parent_lam_2_0 as global_parent_lam,
  parent_lam_distributed as REMAINING_LAM,
  CASE WHEN has_customer = 1 THEN parent_lam_distributed ELSE 0 END as CUSTOMER_REMAINING_LAM,
  
  CASE WHEN has_customer = 1 THEN 'Customer' ELSE 'Prospect' END as dpa_type,
  child_count,
  domestic_parent_max_emp_count,

  has_tier1_icp,
  has_tier2_icp,

  CASE 
    WHEN has_customer = 1 
      AND (
        (segment = 'Large' AND parent_lam_distributed >= 400000 AND (dp_total_cur_arr / NULLIF(dp_total_cur_arr + parent_lam_distributed, 0)) < 0.35)
        OR (segment = 'Mid-Market' AND parent_lam_distributed >= 100000 AND (dp_total_cur_arr / NULLIF(dp_total_cur_arr + parent_lam_distributed, 0)) < 0.35)
      )
    THEN 'High LAM Customer'
    WHEN has_customer = 1 
    THEN 'Low LAM Customer'
    ELSE NULL
  END as lam_classification,

  dp_total_cur_arr as CARR,
  dp_total_py_cur_arr as PY_CARR,
  dp_total_py2_cur_arr as PY2_CARR,
  CASE 
    WHEN (dp_total_cur_arr + parent_lam_distributed) > 0 
    THEN ROUND((dp_total_cur_arr / (dp_total_cur_arr + parent_lam_distributed)) * 100, 2) 
  END as penetration_pct,

  dp_total_cur_seats as total_cur_seats,
  dp_total_fy25_seats as total_fy25_seats,
  dp_total_fy26_seats as total_fy26_seats,
  dp_total_cur_premium_seats as total_cur_premium_seats,
  dp_total_cur_ultimate_seats as total_cur_ultimate_seats,

  dp_total_fy22_arr as total_fy22_arr,
  dp_total_fy23_arr as total_fy23_arr,
  dp_total_fy24_arr as total_fy24_arr,
  dp_total_fy25_arr as total_fy25_arr,
  dp_total_fy26_arr as total_fy26_arr,

  dp_total_fy23_net_arr as total_fy23_net_arr,
  dp_total_fy24_net_arr as total_fy24_net_arr,
  dp_total_fy25_net_arr as total_fy25_net_arr,
  dp_total_fy26_net_arr as total_fy26_net_arr,
  dp_total_ttm_net_arr as total_ttm_net_arr,

  dp_total_fy25_churn_contraction_arr as total_fy25_churn_contraction_arr,
  dp_total_fy26_churn_contraction_arr as total_fy26_churn_contraction_arr,

  dp_total_fy26_open_pipe as total_fy26_open_pipe,
  dp_total_fy27_open_pipe as total_fy27_open_pipe,
  dp_total_fy25_pipe_gen as total_fy25_pipe_gen,
  dp_total_fy26_pipe_gen as total_fy26_pipe_gen,

  dp_total_fy26_atr as total_fy26_atr,
  dp_total_fy27_atr as total_fy27_atr,

  sum_of_domestic_parent_max_emp_counts as parent_total_emp_across_dpas,
  number_of_domestic_parents as parent_dpa_count
  
FROM domestic_parent_details
ORDER BY 
  parent_lam_distributed DESC,
  parent_id,
  du_region,
  carving_geo