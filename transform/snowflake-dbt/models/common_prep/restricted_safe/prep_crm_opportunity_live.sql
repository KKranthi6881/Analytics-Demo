{{
  config(
    tags=['six_hourly']
  )
}}

WITH source AS (
  SELECT *
  FROM {{ ref('prep_crm_opportunity_calcs') }}
  WHERE NOT is_deleted --prep_crm_opportunity L201

),

live_opp AS (

  /* 
    Pull the "live" values for certain fields 
    Context: https://gitlab.com/gitlab-data/analytics/-/issues/18976
  */
  SELECT 
    dim_crm_opportunity_id,
    sales_qualified_source          AS sales_qualified_source_live,
    sales_qualified_source_grouped  AS sales_qualified_source_grouped_live,
    is_edu_oss                      AS is_edu_oss_live,
    opportunity_category            AS opportunity_category_live,
    deal_path                       AS deal_path_live,
    order_type_grouped              AS order_type_grouped_live,
    order_type                      AS order_type_live,
    close_date                      AS close_date_live
  FROM {{ ref('prep_crm_opportunity_calcs') }}
  /* 
    Since hard deletes are invalidated in the snapshot data, 
    deleted opportunities are automatically excluded in this step 
    because they do not have a dbt_valid_to value set to NULL.
  */
  WHERE dbt_valid_to IS NULL

),

live_account AS (

  SELECT 
    account_id                      AS dim_crm_account_id,
    account_geo                     AS parent_crm_account_geo_live, 
    is_jihu_account                 AS is_jihu_account_live
  FROM {{ ref('sfdc_account_source') }}
  WHERE account_id IS NOT NULL -- prep_crm_opportunity L200

),

final AS (

  -- Join live values with snapshot data 
  SELECT
    source.*,

    --live opportunity fields
    live_opp.sales_qualified_source_live,
    live_opp.sales_qualified_source_grouped_live,
    live_opp.is_edu_oss_live,
    live_opp.opportunity_category_live,
    live_opp.deal_path_live,
    live_opp.order_type_grouped_live,
    live_opp.order_type_live,
    live_opp.close_date_live,

    --live account fields
    live_account.parent_crm_account_geo_live,
    live_account.is_jihu_account_live
  FROM source
  LEFT JOIN live_opp
    ON source.dim_crm_opportunity_id = live_opp.dim_crm_opportunity_id
  LEFT JOIN live_account
    ON source.dim_crm_account_id = live_account.dim_crm_account_id

)

SELECT *
FROM final