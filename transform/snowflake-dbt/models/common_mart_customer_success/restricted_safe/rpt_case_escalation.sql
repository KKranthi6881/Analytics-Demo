{{ config(
    tags=["product", "mnpi"],
    snowflake_warehouse=generate_warehouse_name('XL'),
    materialized="table"
) }}

{{ simple_cte([
    ('sfdc_case_source', 'sfdc_case_source'),
    ('salesforce_user', 'salesforce_user'),
    ('mart_arr_all', 'mart_arr_all')
]) }},

arr AS (

  SELECT 
    dim_crm_account_id,
    SUM(arr) AS arr
  FROM mart_arr_all
  WHERE arr_month = DATE_TRUNC('MONTH', DATEADD('MONTH', -1, CURRENT_DATE()))
  GROUP BY 1

),

final AS (

  SELECT
    sfdc_case.account_id,
    sfdc_case.account_owner,
    sfdc_case.case_number,
    sfdc_case.created_date,
    sfdc_case.case_id,
    CONCAT('https://gitlab.lightning.force.com/lightning/r/Case/', sfdc_case.case_id, '/view') AS case_url,
    salesforce_user.full_name__c AS created_by_user,
    salesforce_user.email AS created_by_email,
    sfdc_case.status,
    sfdc_case.subject,
    sfdc_case.current_hosting_environment,
    sfdc_case.account_demographics_region,
    sfdc_case.account_demographics_upa_country,
    sfdc_case.account_demographics_area,
    sfdc_case.account_demographics_role_type,
    sfdc_case.opportunity_id,
    sfdc_case.days_since_last_activity,
    sfdc_case.primary_use_case,
    sfdc_case.competitor,
    sfdc_case.predicted_risk_impact,
    sfdc_case.case_type,
    sfdc_case.general_description_additional_context,
    sfdc_case.who_needs_to_be_involved,
    sfdc_case.severity,
    sfdc_case.customer_meeting_notes,
    sfdc_case.escalation_exit_criteria,
    sfdc_case.product_dri,
    sfdc_case.customer_collaboration_project,
    sfdc_case.case_age_in_days,
    sfdc_case.is_deleted,
    CASE
      WHEN sfdc_case.primary_use_case = 'Infrastructure' THEN 'Platforms & Infrastructure'
      WHEN sfdc_case.primary_use_case = 'CI' THEN 'Core DevOps'
      WHEN sfdc_case.primary_use_case = 'Security (formerly DevSecOps)' THEN 'Security'
      WHEN sfdc_case.primary_use_case = 'SCM' THEN 'Core DevOps'
      WHEN sfdc_case.primary_use_case = 'Agile Planning' THEN 'Core DevOps'
      WHEN sfdc_case.primary_use_case = 'AI' THEN 'AI'
      WHEN sfdc_case.primary_use_case = 'Other' THEN 'Other'
      ELSE 'Other'
    END AS product_area,
    arr.arr AS account_total_arr
  FROM sfdc_case_source
  LEFT JOIN salesforce_user
    ON sfdc_case.created_by_id = salesforce_user.id
  LEFT JOIN arr
    ON sfdc_case.account_id = arr.dim_crm_account_id

)

SELECT *
FROM final