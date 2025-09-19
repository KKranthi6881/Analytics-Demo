{{
  config(
    materialized='table'
  )
}}

WITH pivoted AS (

  SELECT 
    report_date             AS reporting_date,
    dim_installation_id,
    dim_namespace_id,
    namespace_is_internal,
    is_duo_core_features_enabled,
    is_duo_pro_trial,
    is_duo_enterprise_trial,
    {{ dbt_utils.pivot(
          "UPPER(REPLACE(assignable_feature_set,' ', '_'))", 
          dbt_utils.get_column_values(ref('mart_license_utilization_daily'),column="UPPER(REPLACE(assignable_feature_set,' ', '_'))", where="assignable_feature_set IS NOT NULL AND assignable_feature_set != 'Duo Core'"),
          agg='sum',
          then_value='license_users',
          else_value="NULL",
          suffix='_LICENSE_USERS_COALESCED'
      ) }},
    {{ dbt_utils.pivot(
          "UPPER(REPLACE(assignable_feature_set,' ', '_'))", 
          dbt_utils.get_column_values(ref('mart_license_utilization_daily'),column="UPPER(REPLACE(assignable_feature_set,' ', '_'))", where="assignable_feature_set IS NOT NULL AND assignable_feature_set != 'Duo Core'"),
          agg='sum',
          then_value='billable_users',
          else_value="NULL",
          suffix='_BILLABLE_USERS_COALESCED'
      ) }}
  FROM {{ ref('mart_license_utilization_daily') }}
  GROUP BY ALL

)

SELECT *,
      -- Duo Core metrics use a different calculation methodology than other Duo products:
    -- Duo Core Eligible Users = Base License Users - Add-on Billable Users (where Duo Core toggled on)
    CASE WHEN pivoted.is_duo_core_features_enabled = TRUE
      THEN pivoted.gitlab_license_users - (ZEROIFNULL(pivoted.duo_pro_billable_user_count) + ZEROIFNULL(pivoted.duo_enterprise_billable_user_count) + ZEROIFNULL(pivoted.duo_amazon_q_billable_user_count))
      ELSE NULL
    END                                                                                                                                                                                                                                 AS duo_core_license_user_count,
    -- Duo Core Allocated Users = Base Billable Users - Add-on Billable Users (where Duo Core toggled on)
    GREATEST(0,
      CASE WHEN pivoted.is_duo_core_features_enabled = TRUE
        THEN pivoted.gitlab_billable_users - (ZEROIFNULL(pivoted.duo_pro_billable_user_count) + ZEROIFNULL(pivoted.duo_enterprise_billable_user_count) + ZEROIFNULL(pivoted.duo_amazon_q_billable_user_count))
        ELSE NULL
      END)                                                                                                                                                                                                                              AS duo_core_billable_user_count,
    -- Duo Core Utilization Rate = Duo Core Billable Users / Duo Core Licensed Users
    -- duo_core_billable_user_count / NULLIFZERO(duo_core_license_user_count)
FROM pivoted
WHERE duo_pro_license_users IS NOT NULL
  OR duo_enterprise_license_users IS NOT NULL
  OR duo_with_amazon_q_license_users IS NOT NULL
  OR enterprise_agile_planning_license_users IS NOT NULL
  OR is_duo_core_features_enabled IS NOT NULL
