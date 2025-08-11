{{ config(
    tags=["product", "mnpi"],
    snowflake_warehouse=generate_warehouse_name('XL'),
    materialized="table"
) }}

{{ simple_cte([
    ('sfdc_case', 'sfdc_case_source'),
    ('sfdc_user', 'sfdc_users_source'),
    ('mart_arr', 'mart_arr')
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
    sfdc_case.account_id::VARCHAR                                                               AS case_account_id,
    sfdc_case.account_owner::VARCHAR                                                            AS case_account_owner,
    sfdc_case.case_number::VARCHAR                                                              AS case_number,
    sfdc_case.created_date::TIMESTAMP                                                           AS case_created_date,
    sfdc_case.case_id::VARCHAR                                                                  AS case_id,
    CONCAT('https://gitlab.lightning.force.com/lightning/r/Case/', sfdc_case.case_id, '/view')  AS case_url,
    sfdc_user.name::VARCHAR                                                                     AS created_by_user,
    sfdc_user.user_email::VARCHAR                                                               AS created_by_email,
    sfdc_case.status::VARCHAR                                                                   AS case_status,
    sfdc_case.subject::VARCHAR                                                                  AS case_subject,
    sfdc_case.current_hosting_environment::VARCHAR                                              AS case_current_hosting_environment,
    sfdc_case.account_demographics_region::VARCHAR                                              AS case_account_demographics_region,
    sfdc_case.account_demographics_upa_country::VARCHAR                                         AS case_account_demographics_upa_country,
    sfdc_case.account_demographics_area::VARCHAR                                                AS case_account_demographics_area,
    sfdc_case.account_demographics_role_type::VARCHAR                                           AS case_account_demographics_role_type,
    sfdc_case.opportunity_id::VARCHAR                                                           AS case_opportunity_id,
    sfdc_case.days_since_last_activity::INTEGER                                                 AS case_days_since_last_activity,
    sfdc_case.primary_use_case::VARCHAR                                                         AS case_primary_use_case,
    sfdc_case.competitor::VARCHAR                                                               AS case_competitor,
    sfdc_case.predicted_risk_impact::VARCHAR                                                    AS case_predicted_risk_impact,
    sfdc_case.case_type::VARCHAR                                                                AS case_type,
    sfdc_case.general_description_additional_context::VARCHAR                                   AS case_general_description_additional_context,
    sfdc_case.who_needs_to_be_involved::VARCHAR                                                 AS case_who_needs_to_be_involved,
    sfdc_case.severity::VARCHAR                                                                 AS case_severity,
    sfdc_case.customer_meeting_notes::VARCHAR                                                   AS case_customer_meeting_notes,
    sfdc_case.escalation_exit_criteria::VARCHAR                                                 AS case_escalation_exit_criteria,
    sfdc_case.product_dri::VARCHAR                                                              AS case_product_dri,
    sfdc_case.customer_collaboration_project::VARCHAR                                           AS case_customer_collaboration_project,
    sfdc_case.case_age_in_days::INTEGER                                                         AS case_age_in_days,
    sfdc_case.is_deleted::BOOLEAN                                                               AS is_case_deleted,
    CASE
      WHEN sfdc_case.primary_use_case = 'Infrastructure' THEN 'Platforms & Infrastructure'
      WHEN sfdc_case.primary_use_case = 'Security (formerly DevSecOps)' THEN 'Security'
      WHEN sfdc_case.primary_use_case = 'AI' THEN 'AI'
      WHEN sfdc_case.primary_use_case IN ('CI', 'SCM', 'Agile Planning')  THEN 'Core DevOps'
      ELSE 'Other'
    END::VARCHAR                                                                                AS case_product_area,
    arr.arr::DECIMAL(15,3)                                                                      AS account_total_arr
  FROM sfdc_case
  LEFT JOIN sfdc_user
    ON sfdc_case.created_by_id = sfdc_user.user_id
  LEFT JOIN arr
    ON sfdc_case.account_id = arr.dim_crm_account_id

)

SELECT *
FROM final