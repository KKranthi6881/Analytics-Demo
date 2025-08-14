{{ config(
    tags=["six_hourly"]
) }}

{{ simple_cte([
    ('opportunities', 'mart_crm_opportunity'),
    ('fy25_base_prospects', 'prep_base_prospect_fy25')
]) }},

combined_base_prospect_segments AS (

  SELECT 
    opportunities.dim_crm_opportunity_id,
    opportunities.close_date,
    opportunities.close_fiscal_year,
    opportunities.close_fiscal_quarter_name,
    opportunities.report_segment,
    opportunities.is_mid_market_plus,
    opportunities.is_mid_market_plus_calculated,
    opportunities.dim_crm_account_id,
    opportunities.is_base_prospect_account                            AS is_base_prospect_account_fy26,
    fy25_base_prospects.is_base_prospect_opportunity_fy25,

    CASE
      -- Base prospect accounts may have old closed lost opps, or old churned customers with associated opps. Those are not base.
      WHEN opportunities.close_fiscal_year < 2025
        OR opportunities.close_fiscal_year IS NULL
        THEN opportunities.report_segment
      -- fy25 opportunities
      WHEN opportunities.close_fiscal_year = 2025
        AND opportunities.report_segment != 'SMB' 
        AND opportunities.report_segment IS NOT NULL
        THEN opportunities.report_segment
      -- we don't have a BASE role for FY25, so we still need to decide if an opp is in BASE or SMB manually.
      WHEN opportunities.close_fiscal_year = 2025
        AND (opportunities.report_segment = 'SMB' OR opportunities.report_segment IS NULL)
        AND fy25_base_prospects.is_base_prospect_opportunity_fy25 = TRUE
        THEN 'BASE' 
      -- if the base prospect box is not true (F/Null), then FY25 opps need to go into SMB - minus base
      WHEN opportunities.close_fiscal_year = 2025
        AND opportunities.report_segment = 'SMB' 
        AND (fy25_base_prospects.is_base_prospect_opportunity_fy25 = FALSE
          OR fy25_base_prospects.is_base_prospect_opportunity_fy25 IS NULL)
        THEN 'SMB - MINUS BASE' 
      -- fy26 opportunities leverage the report_segment and the base role
      WHEN opportunities.close_fiscal_year >=  2026
        AND opportunities.report_segment != 'SMB' 
        AND opportunities.report_segment IS NOT NULL
        THEN opportunities.report_segment
      -- use the built-in base role now for FY26 opps, no calculation needed.
      WHEN opportunities.report_role_name IN  ('ASM_SMB_BASE', 'AE_SMB_BASE')
        THEN 'BASE'
      -- group everything else into smb minus base, as directed by Matt
      ELSE 'SMB - MINUS BASE'
      END                                                              AS base_prospect_report_region_combined,                                                             
      base_prospect_report_region_combined                             AS base_prospect_report_segment_combined --to be deprecated
  FROM opportunities 
  LEFT JOIN fy25_base_prospects
      ON opportunities.dim_crm_opportunity_id = fy25_base_prospects.dim_crm_opportunity_id

),

final AS (

  SELECT 
    dim_crm_opportunity_id,
    dim_crm_account_id,
    report_segment,
    close_date,
    close_fiscal_quarter_name,
    close_fiscal_year,
    is_base_prospect_account_fy26,
    is_base_prospect_opportunity_fy25,
    base_prospect_report_segment_combined, -- to be deprecated
    base_prospect_report_region_combined,
    -- is_mid_market_plus with no special YoY BASE logic applied
    is_mid_market_plus,

    -- the calculated version of is_mid_market_plus which includes the opportunities which would have been Base in FY25 - for YoY reporting.
    is_mid_market_plus_calculated
  FROM combined_base_prospect_segments 

)

SELECT *
FROM final