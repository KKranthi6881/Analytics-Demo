{{ simple_cte([
    ('mart_crm_opportunity','mart_crm_opportunity'),
    ('prep_base_prospect_account_2024','prep_base_prospect_account_2024')
]) }},

adding_base_segments AS (

  SELECT 
    mart_crm_opportunity.*,
    COALESCE(
        IFF(prep_base_prospect_account_2024.base_prospect_type_2024 IN ('Base - Mid-Market', 'Base - Large'), 
        TRUE, FALSE), 
      FALSE)                                                                                           AS is_base_prospect_account_2024,

    COALESCE(
        IFF(prep_base_prospect_account_2024.base_prospect_type_2024 IN ('Base - Mid-Market', 'Base - Large'),
        mart_crm_opportunity.report_segment,'Not base account in 2024'), 
      'Not base account in 2024')                                                                      AS base_prospect_account_2024_segment

  FROM mart_crm_opportunity
  LEFT JOIN prep_base_prospect_account_2024
      ON mart_crm_opportunity.dim_crm_account_id = prep_base_prospect_account_2024.dim_crm_account_id

)
SELECT *
FROM adding_base_segments
