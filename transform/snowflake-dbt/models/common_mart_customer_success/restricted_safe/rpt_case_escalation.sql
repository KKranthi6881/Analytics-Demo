{{ config(
    tags=["product", "mnpi"],
    snowflake_warehouse=generate_warehouse_name('XL'),
    materialized="table"
) }}



arr AS (

  SELECT 
    dim_crm_account_id,
    SUM(arr) AS arr
  FROM PROD.RESTRICTED_SAFE_COMMON_MART_SALES.mart_arr_all
  WHERE arr_month = DATE_TRUNC('MONTH', DATEADD('MONTH', -1, CURRENT_DATE()))
  GROUP BY 1

),

final AS (

  SELECT
    PROD.WORKSPACE_SALES.SFDC_CASE.account_id,
    PROD.WORKSPACE_SALES.SFDC_CASE.account_owner,
    PROD.WORKSPACE_SALES.SFDC_CASE.case_number,
    PROD.WORKSPACE_SALES.SFDC_CASE.created_date,
    PROD.WORKSPACE_SALES.SFDC_CASE.case_id,
    concat('https://gitlab.lightning.force.com/lightning/r/Case/',c.id,'/view')                                       AS case_url,
    RAW.SALESFORCE_V2_STITCH.USER.full_name__c                                                                        AS created_by_user,
    RAW.SALESFORCE_V2_STITCH.USER.email                                                                               AS created_by_email,
    PROD.WORKSPACE_SALES.SFDC_CASE.status,
    PROD.WORKSPACE_SALES.SFDC_CASE.subject,
    PROD.WORKSPACE_SALES.SFDC_CASE.current_hosting_environment,
    PROD.WORKSPACE_SALES.SFDC_CASE.account_demographics_region,
    PROD.WORKSPACE_SALES.SFDC_CASE.account_demographics_upa_country,
    PROD.WORKSPACE_SALES.SFDC_CASE.account_demographics_area,
    PROD.WORKSPACE_SALES.SFDC_CASE.account_demographics_role_type,
    PROD.WORKSPACE_SALES.SFDC_CASE.opportunity_id,
    PROD.WORKSPACE_SALES.SFDC_CASE.days_since_last_activity,
    PROD.WORKSPACE_SALES.SFDC_CASE.primary_use_case,
    PROD.WORKSPACE_SALES.SFDC_CASE.competitor,
    PROD.WORKSPACE_SALES.SFDC_CASE.predicted_risk_impact,
    PROD.WORKSPACE_SALES.SFDC_CASE.case_type,
    PROD.WORKSPACE_SALES.SFDC_CASE.general_description_additional_context,
    PROD.WORKSPACE_SALES.SFDC_CASE.who_needs_to_be_involved,
    PROD.WORKSPACE_SALES.SFDC_CASE.severity,
    PROD.WORKSPACE_SALES.SFDC_CASE.customer_meeting_notes,
    PROD.WORKSPACE_SALES.SFDC_CASE.escalation_exit_criteria,
    PROD.WORKSPACE_SALES.SFDC_CASE.product_dri,
    PROD.WORKSPACE_SALES.SFDC_CASE.customer_collaboration_project,
    PROD.WORKSPACE_SALES.SFDC_CASE.case_age_in_days,
    PROD.WORKSPACE_SALES.SFDC_CASE.is_deleted,
    CASE
      WHEN PROD.WORKSPACE_SALES.SFDC_CASE.primary_use_case = 'Infrastructure' THEN 'Platforms & Infrastructure'
      WHEN PROD.WORKSPACE_SALES.SFDC_CASE.primary_use_case = 'CI' THEN 'Core DevOps'
      WHEN PROD.WORKSPACE_SALES.SFDC_CASE.primary_use_case = 'Security (formerly DevSecOps)' THEN 'Security'
      WHEN PROD.WORKSPACE_SALES.SFDC_CASE.primary_use_case = 'SCM' THEN 'Core DevOps'
      WHEN PROD.WORKSPACE_SALES.SFDC_CASE.primary_use_case = 'Agile Planning' THEN 'Core DevOps'
      WHEN PROD.WORKSPACE_SALES.SFDC_CASE.primary_use_case = 'AI' THEN 'AI'
      WHEN PROD.WORKSPACE_SALES.SFDC_CASE.primary_use_case = 'Other' THEN 'Other'
      ELSE 'Other'  -- Default case for any unmapped values
    END                                                                                                             AS product_area,
    arr.arr                                                                                                         AS account_total_arr
  FROM PROD.WORKSPACE_SALES.SFDC_CASE AS sfdc_case
  LEFT JOIN RAW.SALESFORCE_V2_STITCH.USER AS salesforce_user
    ON sfdc_case.created_by_id = salesforce_user.id
  LEFT JOIN arr
    ON sfdc_case.account_id = arr.dim_crm_account_id
  -- WHERE sfdc_case.is_escalated = 'Yes' AND NOT sfdc_case.is_closed

)

SELECT *
FROM final