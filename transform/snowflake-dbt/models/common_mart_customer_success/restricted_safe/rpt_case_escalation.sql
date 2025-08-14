{{ config(
    tags=["product", "mnpi"],
    snowflake_warehouse=generate_warehouse_name('XL'),
    materialized="table"
) }}

{{ simple_cte([
    ('prep_crm_case',  'prep_crm_case'),
    ('dim_crm_user',   'dim_crm_user'),
    ('mart_arr',       'mart_arr')
]) }},

arr AS (

  SELECT 
    dim_crm_account_id,
    SUM(arr) AS arr
  FROM mart_arr
  WHERE arr_month = DATE_TRUNC('MONTH', DATEADD('MONTH', -1, CURRENT_DATE()))
  GROUP BY 1

),

final AS (

  SELECT
    prep_crm_case.dim_crm_account_id                                                       AS dim_crm_account_id,
    prep_crm_case.account_owner                                                            AS account_owner,
    prep_crm_case.created_date                                                             AS created_date,
    prep_crm_case.case_number                                                              AS case_number,
    prep_crm_case.case_id                                                                  AS case_id,
    CONCAT('https://gitlab.lightning.force.com/lightning/r/Case/', prep_crm_case.case_id, '/view')  AS case_url,
    dim_crm_user.user_name                                                                 AS created_by_user,
    dim_crm_user.user_email                                                                AS created_by_email,
    prep_crm_case.status                                                                   AS status,
    prep_crm_case.subject                                                                  AS subject,
    prep_crm_case.current_hosting_environment                                              AS current_hosting_environment,
    prep_crm_case.account_demographics_region                                              AS account_demographics_region,
    prep_crm_case.account_demographics_upa_country                                         AS account_demographics_upa_country,
    prep_crm_case.account_demographics_area                                                AS account_demographics_area,
    prep_crm_case.account_demographics_role_type                                           AS account_demographics_role_type,
    prep_crm_case.opportunity_id                                                           AS opportunity_id,
    prep_crm_case.days_since_last_activity                                                 AS days_since_last_activity,
    prep_crm_case.primary_use_case                                                         AS primary_use_case,
    prep_crm_case.competitor                                                               AS competitor,
    prep_crm_case.predicted_risk_impact                                                    AS predicted_risk_impact,
    prep_crm_case.case_type                                                                AS case_type,
    prep_crm_case.general_description_additional_context                                   AS general_description_additional_context,
    prep_crm_case.who_needs_to_be_involved                                                 AS who_needs_to_be_involved,
    prep_crm_case.severity                                                                 AS severity,
    prep_crm_case.customer_meeting_notes                                                   AS customer_meeting_notes,
    prep_crm_case.escalation_exit_criteria                                                 AS escalation_exit_criteria,
    prep_crm_case.product_dri                                                              AS product_dri,
    prep_crm_case.customer_collaboration_project                                           AS customer_collaboration_project,
    prep_crm_case.case_age_in_days                                                         AS case_age_in_days,
    prep_crm_case.is_deleted                                                               AS is_case_deleted,
    CASE
      WHEN prep_crm_case.primary_use_case = 'Infrastructure' THEN 'Platforms & Infrastructure'
      WHEN prep_crm_case.primary_use_case = 'Security (formerly DevSecOps)' THEN 'Security'
      WHEN prep_crm_case.primary_use_case = 'AI' THEN 'AI'
      WHEN prep_crm_case.primary_use_case IN ('CI', 'SCM', 'Agile Planning')  THEN 'Core DevOps'
      ELSE 'Other'
    END                                                                                AS product_area,
    arr.arr                                                                            AS account_total_arr
  FROM prep_crm_case
  LEFT JOIN dim_crm_user
    ON prep_crm_case.created_by_id = dim_crm_user.dim_crm_user_id
  LEFT JOIN arr
    ON prep_crm_case.dim_crm_account_id = arr.dim_crm_account_id

)

SELECT *
FROM final