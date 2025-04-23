{{
  config(
    materialized='table'
  )
}}

{% set assignable_feature_set_clean = dbt_utils.get_column_values(ref('fct_license_utilization'),column="REPLACE(assignable_feature_set,' ','_')", where="assignable_feature_set IS NOT NULL") | upper | list %}

WITH pivoted AS (

  SELECT 
    report_date AS reporting_date,
    dim_installation_id,
    dim_namespace_id,
    --dim_subscription_id,
    namespace_is_internal,
    is_duo_pro_trial,
    is_duo_enterprise_trial,
    {{ dbt_utils.pivot(
          'assignable_feature_set', 
          dbt_utils.get_column_values(ref('fct_license_utilization'),column="UPPER(REPLACE(assignable_feature_set,' ', '_'))", where="assignable_feature_set IS NOT NULL"),
          agg='max',
          then_value='license_users',
          else_value="NULL",
          suffix='_LICENSE_USERS'
      ) }},
    {{ dbt_utils.pivot(
          'assignable_feature_set', 
          dbt_utils.get_column_values(ref('fct_license_utilization'),column="UPPER(REPLACE(assignable_feature_set,' ', '_'))", where="assignable_feature_set IS NOT NULL"),
          agg='max',
          then_value='billable_users',
          else_value="NULL",
          suffix='_BILLABLE_USERS'
      ) }}
  FROM {{ ref('fct_license_utilization') }}
  GROUP BY ALL

)
SELECT *
FROM pivoted
WHERE duo_pro_license_users != 0
  OR duo_enterprise_license_users != 0
  OR duo_with_amazon_q_license_users != 0