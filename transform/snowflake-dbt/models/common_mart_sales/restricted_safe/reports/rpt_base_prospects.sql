{{ simple_cte([
    ('mart_crm_opportunity', 'mart_crm_opportunity'),
    ('dim_crm_account', 'dim_crm_account'),
    ('fy25_base_prospects', 'prep_base_prospect_fy25')
]) }},

fy25_base_prospects_segments AS (

  SELECT 
    opportunities.dim_crm_opportunity_id,
    CASE
    -- Base prospect accounts may have old closed lost opps, or old churned customers with associated opps. Those are not base.
    WHEN opportunities.close_fiscal_year < 2025
      OR opportunities.close_fiscal_year IS NULL
      THEN opportunities.report_segment
    -- base segments are only built on smb or null report segments, and in FY25
    WHEN opportunities.report_segment != 'SMB' 
      AND opportunities.report_segment IS NOT NULL
      THEN opportunities.report_segment
    WHEN (opportunities.report_segment = 'SMB' OR opportunities.report_segment IS NULL)
      AND fy25_base_prospects.is_base_prospect_account_fy25 = TRUE
      AND fy25_base_prospects.parent_crm_account_max_family_employee >= 4000 
      AND opportunities.close_fiscal_year >= 2025 
      THEN 'BASE - LARGE'
    WHEN (opportunities.report_segment = 'SMB' OR opportunities.report_segment IS NULL)
      AND fy25_base_prospects.is_base_prospect_account_fy25 = TRUE
      AND (fy25_base_prospects.parent_crm_account_max_family_employee < 4000 
        OR fy25_base_prospects.parent_crm_account_max_family_employee IS NULL)
      AND opportunities.close_fiscal_year >= 2025
      THEN 'BASE - MID-MARKET'
    -- if the base prospect box is not true (F/Null), then FY25 opps need to go into SMB - minus base
    WHEN opportunities.report_segment = 'SMB' 
      AND (fy25_base_prospects.is_base_prospect_account_fy25 = FALSE
        OR fy25_base_prospects.is_base_prospect_account_fy25 IS NULL)
      AND opportunities.close_fiscal_year >= 2025
      THEN 'SMB - MINUS BASE' END                                AS base_prospect_report_segment_fy25
  FROM mart_crm_opportunity AS opportunities
    LEFT JOIN fy25_base_prospects
        ON opportunities.dim_crm_account_id = fy25_base_prospects.dim_crm_account_id

),

fy26_base_prospects_segments AS (
  SELECT 
    opportunities.dim_crm_opportunity_id,
    dim_crm_account.is_base_prospect_account AS is_fy26_base_prospect_account,
    CASE
    -- Base prospect accounts may have old closed lost opps, or old churned customers with associated opps. Those are not base.
    WHEN opportunities.close_fiscal_year < 2026
      OR opportunities.close_fiscal_year IS NULL
      THEN opportunities.report_segment
    -- base segments are only built on smb or null report segments, and in FY26
    WHEN opportunities.report_segment != 'SMB' 
      AND opportunities.report_segment IS NOT NULL
      THEN opportunities.report_segment
    WHEN (opportunities.report_segment = 'SMB' OR opportunities.report_segment IS NULL)
      AND is_fy26_base_prospect_account = TRUE
      AND dim_crm_account.parent_crm_account_max_family_employee >= 4000 
      AND opportunities.close_fiscal_year >= 2026 
      THEN 'BASE - LARGE'
    WHEN (opportunities.report_segment = 'SMB' OR opportunities.report_segment IS NULL)
      AND is_fy26_base_prospect_account = TRUE
      AND (dim_crm_account.parent_crm_account_max_family_employee < 4000 
        OR dim_crm_account.parent_crm_account_max_family_employee IS NULL)
      AND opportunities.close_fiscal_year >= 2026
      THEN 'BASE - MID-MARKET'
    -- if the base prospect box is not true (F/Null), then FY25 opps need to go into SMB - minus base
    WHEN opportunities.report_segment = 'SMB' 
      AND (is_fy26_base_prospect_account = FALSE
        OR is_fy26_base_prospect_account IS NULL)
      AND opportunities.close_fiscal_year >= 2026
      THEN 'SMB - MINUS BASE' END                                AS base_prospect_report_segment_fy26
FROM mart_crm_opportunity AS opportunities
  LEFT JOIN dim_crm_account
      ON opportunities.dim_crm_account_id = dim_crm_account.dim_crm_account_id
),

combined_base_prospect_segments AS (
  SELECT 
    opportunities.dim_crm_opportunity_id,
    opportunities.close_date,
    opportunities.report_segment,
    dim_crm_account.dim_crm_account_id,
    dim_crm_account.is_base_prospect_account AS is_fy26_base_prospect_account,
    CASE
    -- Base prospect accounts may have old closed lost opps, or old churned customers with associated opps. Those are not base.
      WHEN opportunities.close_fiscal_year < 2025
        OR opportunities.close_fiscal_year IS NULL
        THEN opportunities.report_segment
     -- handle fy25 opps
      WHEN opportunities.close_fiscal_year = 2025
        AND opportunities.report_segment != 'SMB' 
        AND opportunities.report_segment IS NOT NULL
        THEN opportunities.report_segment
      WHEN opportunities.close_fiscal_year = 2025
        AND (opportunities.report_segment = 'SMB' OR opportunities.report_segment IS NULL)
        AND fy25_base_prospects.is_base_prospect_account_fy25 = TRUE
        AND fy25_base_prospects.parent_crm_account_max_family_employee >= 4000 
        THEN 'BASE - LARGE'
      WHEN opportunities.close_fiscal_year = 2025
        AND (opportunities.report_segment = 'SMB' OR opportunities.report_segment IS NULL)
        AND fy25_base_prospects.is_base_prospect_account_fy25 = TRUE
        AND (fy25_base_prospects.parent_crm_account_max_family_employee < 4000 
          OR fy25_base_prospects.parent_crm_account_max_family_employee IS NULL)
        THEN 'BASE - MID-MARKET'
         -- if the base prospect box is not true (F/Null), then FY25 opps need to go into SMB - minus base
      WHEN opportunities.close_fiscal_year = 2025
        AND opportunities.report_segment = 'SMB' 
        AND (fy25_base_prospects.is_base_prospect_account_fy25 = FALSE
          OR fy25_base_prospects.is_base_prospect_account_fy25 IS NULL)
        THEN 'SMB - MINUS BASE' 

    -- handle fy26 opps
      WHEN opportunities.close_fiscal_year >=  2026
        AND opportunities.report_segment != 'SMB' 
        AND opportunities.report_segment IS NOT NULL
        THEN opportunities.report_segment
      WHEN opportunities.close_fiscal_year >=  2026
        AND (opportunities.report_segment = 'SMB' OR opportunities.report_segment IS NULL)
        AND is_fy26_base_prospect_account = TRUE
        AND dim_crm_account.parent_crm_account_max_family_employee >= 4000 
        THEN 'BASE - LARGE'
      WHEN opportunities.close_fiscal_year >=  2026
        AND (opportunities.report_segment = 'SMB' OR opportunities.report_segment IS NULL)
        AND is_fy26_base_prospect_account = TRUE
        AND (dim_crm_account.parent_crm_account_max_family_employee < 4000 
          OR dim_crm_account.parent_crm_account_max_family_employee IS NULL)
        THEN 'BASE - MID-MARKET'
         -- if the base prospect box is not true (F/Null), then FY26 opps need to go into SMB - minus base
      WHEN  opportunities.close_fiscal_year >=  2026
        AND opportunities.report_segment = 'SMB' 
        AND (is_fy26_base_prospect_account = FALSE
          OR is_fy26_base_prospect_account IS NULL)
        THEN 'SMB - MINUS BASE' END                                AS base_prospect_report_segment_combined
     FROM mart_crm_opportunity AS opportunities
  LEFT JOIN dim_crm_account
      ON opportunities.dim_crm_account_id = dim_crm_account.dim_crm_account_id
  LEFT JOIN fy25_base_prospects
      ON opportunities.dim_crm_account_id = fy25_base_prospects.dim_crm_account_id
),

final AS (

  SELECT 
    combined.dim_crm_opportunity_id,
    combined.dim_crm_account_id,
    combined.report_segment,
    combined.close_date,
    combined.base_prospect_report_segment_combined
  FROM combined_base_prospect_segments AS combined
  LEFT JOIN fy25_base_prospects_segments AS fy25
      ON combined.dim_crm_opportunity_id = fy25.dim_crm_opportunity_id
  LEFT JOIN fy26_base_prospects_segments AS fy26
      ON combined.dim_crm_opportunity_id = fy26.dim_crm_opportunity_id
)
SELECT *
FROM final

