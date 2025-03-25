{{ simple_cte([
    ('mart_crm_opportunity_daily_snapshot','mart_crm_opportunity_daily_snapshot'),
    ('prep_base_prospect_account_2024','prep_base_prospect_account_2024')
]) }},

opportunities AS (

  SELECT *
  FROM mart_crm_opportunity_daily_snapshot
  WHERE snapshot_date = '2024-02-01' -- this is the date used to evaluate whether an opportunity was linked to a base account in that year

),

adding_base_segments AS (

  SELECT 
    opportunities.*,
    base_prospect_type_2024, -- for testing purposes but possibly could be removed 
    is_base_prospect_account_2024,
    CASE
    -- only calculate Base segments for FY25+ opps. 
    -- Base prospect accounts may have old closed lost opps, or old churned customers with associated opps. Those are not base.
      WHEN close_fiscal_year < 2025
        OR close_fiscal_year IS NULL
        THEN report_segment
    -- base segments are only built on smb or null report segments, and in FY25
      WHEN report_segment != 'SMB' 
        AND report_segment IS NOT NULL
        THEN report_segment
      WHEN (report_segment = 'SMB' OR report_segment IS NULL)
        AND is_base_prospect_account_2024 = TRUE
        AND parent_crm_account_max_family_employee >= 4000 
        AND close_fiscal_year >= 2025 
        THEN 'BASE - LARGE'
      WHEN (report_segment = 'SMB' OR report_segment IS NULL)
        AND is_base_prospect_account_2024 = TRUE
        AND (parent_crm_account_max_family_employee < 4000 
          OR parent_crm_account_max_family_employee IS NULL)
        AND close_fiscal_year >= 2025
        THEN 'BASE - MID-MARKET'
         -- if the base prospect box is not true (F/Null), then FY26 opps need to go into SMB - minus base
      WHEN report_segment = 'SMB' 
        AND (is_base_prospect_account_2024 = FALSE
          OR is_base_prospect_account_2024 IS NULL)
        AND close_fiscal_year >= 2025
        THEN 'SMB - MINUS BASE' END                                AS base_prospect_report_segment_2024

  FROM opportunities
  LEFT JOIN prep_base_prospect_account_2024
      ON opportunities.dim_crm_account_id = prep_base_prospect_account_2024.dim_crm_account_id

)
SELECT *
FROM adding_base_segments
