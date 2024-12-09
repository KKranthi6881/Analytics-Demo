{{
  config(
    tags=['six_hourly']
  )
}}

WITH source AS (
  SELECT *
  FROM {{ ref('prep_crm_opportunity_calcs') }}
),

live_opp AS (

  SELECT 
    sales_qualified_source                                                AS sales_qualified_source_live,
    sales_qualified_source_grouped                                        AS sales_qualified_source_grouped_live,
    is_edu_oss                                                            AS is_edu_oss_live,
    opportunity_category                                                  AS opportunity_category_live,
    is_jihu_account                                                       AS is_jihu_account_live,
    deal_path                                                             AS deal_path_live,
    parent_crm_account_geo                                                AS parent_crm_account_geo_live,
    order_type_grouped                                                    AS order_type_grouped_live,
    order_type                                                            AS order_type_live,
    close_date                                                            AS close_date_live
  FROM {{ ref('prep_crm_opportunity_calcs') }}
  WHERE dbt_valid_to IS NULL

),

live_account AS (

  SELECT 
    account_geo                                            AS parent_crm_account_geo
  FROM {{ ref('sfdc_account_snapshots_source') }}
  WHERE dbt_valid_to IS NULL

  
),

final AS (
  SELECT
    source.*,
    live_opportuni.close_date         AS close_date_live,
    live.order_type_stamped AS live_order_type_stamped
  FROM source
  LEFT JOIN live_opp
    ON source.opportunity_id = live_opp.opportunity_id
  LEFT JOIN live_account
    ON source.account_id = live_account.account_id

)

SELECT *
FROM final