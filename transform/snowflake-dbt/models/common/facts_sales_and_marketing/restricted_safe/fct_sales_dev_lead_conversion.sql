{{ config(materialized='table') }}

{{ simple_cte([
    ('prep_crm_opportunity','prep_crm_opportunity'),
    ('prep_crm_task', 'prep_crm_task'),
    ('prep_crm_event', 'prep_crm_event'),
    ('sfdc_lead_source', 'sfdc_lead_source'),
    ('prep_crm_person', 'prep_crm_person'),
    ('sfdc_opportunity_contact_role_source', 'sfdc_opportunity_contact_role_source'),
    ('prep_date', 'prep_date'),
    ('prep_crm_user', 'prep_crm_user')
  ]) 
}},


sales_dev_opps AS (
    SELECT
        prep_crm_opportunity.dim_crm_opportunity_id,
        prep_crm_opportunity.dim_crm_account_id,
        prep_crm_opportunity.crm_sales_dev_rep_id,
        prep_crm_opportunity.crm_business_dev_rep_id,
        IFNULL(prep_crm_opportunity.crm_business_dev_rep_id, prep_crm_opportunity.crm_sales_dev_rep_id) AS sdr_bdr_user_id,
        prep_crm_opportunity.arr_created_date,
        prep_crm_opportunity.stage_1_discovery_date
    FROM prep_crm_opportunity
    WHERE (sdr_bdr_user_id IS NOT NULL 
         OR prep_crm_opportunity.sales_qualified_source  = 'SDR Generated')
    AND (prep_crm_opportunity.stage_1_discovery_date >= '2023-02-01' 
         OR prep_crm_opportunity.arr_created_date >= '2023-02-01')
    AND prep_crm_opportunity.is_live = TRUE 
),

merged_person_base AS (

  SELECT
    prep_crm_person.dim_crm_person_id,
    sfdc_lead_source.converted_contact_id AS sfdc_record_id,
    sfdc_lead_source.lead_id              AS original_lead_id,
    sales_dev_opps.dim_crm_opportunity_id,
    sales_dev_opps.stage_1_discovery_date,
    prep_crm_person.dim_crm_account_id
  FROM sfdc_lead_source
  LEFT JOIN prep_crm_person
    ON sfdc_lead_source.converted_contact_id = prep_crm_person.sfdc_record_id
  LEFT JOIN sales_dev_opps
    ON converted_opportunity_id = dim_crm_opportunity_id
  WHERE converted_contact_id IS NOT NULL

),

contacts_on_opps AS (

  SELECT
    sfdc_opportunity_contact_role_source.contact_id AS sfdc_record_id,
    prep_crm_person.dim_crm_person_id,
    sfdc_opportunity_contact_role_source.contact_role,
    sfdc_opportunity_contact_role_source.is_primary_contact,
    sales_dev_opps.dim_crm_opportunity_id,
    sales_dev_opps.sdr_bdr_user_id AS dim_crm_user_id
  FROM sfdc_opportunity_contact_role_source
  LEFT JOIN prep_crm_person
    ON sfdc_opportunity_contact_role_source.contact_id = prep_crm_person.sfdc_record_id
  INNER JOIN sales_dev_opps
    ON sfdc_opportunity_contact_role_source.opportunity_id = sales_dev_opps.dim_crm_opportunity_id

),

activity_base AS (

  SELECT
    prep_crm_event.event_id                    AS activity_id,
    prep_crm_event.dim_crm_user_id,
    prep_crm_event.dim_crm_opportunity_id,
    prep_crm_event.dim_crm_account_id,
    prep_crm_event.sfdc_record_id,
--    prep_crm_event.dim_crm_person_id,
    prep_crm_user.dim_crm_user_id               AS booked_by_user_id,
    prep_crm_event.event_date                   AS activity_date,
    prep_date.day_of_fiscal_quarter_normalised  AS activity_day_of_fiscal_quarter,
    prep_date.fiscal_quarter_name_fy            AS activity_fiscal_quarter_name,
    'Event'                                     AS activity_type,
    prep_crm_event.event_type                   AS activity_subtype
  FROM prep_crm_event
  LEFT JOIN prep_crm_user
    ON booked_by_employee_number = prep_crm_user.employee_number
  LEFT JOIN prep_date
    ON prep_crm_event.event_date = prep_date.date_day
  INNER JOIN sales_dev_opps
    ON prep_crm_event.dim_crm_user_id = sales_dev_opps.sdr_bdr_user_id
      OR booked_by_user_id = sales_dev_opps.sdr_bdr_user_id
  WHERE activity_date BETWEEN '2023-01-01' AND CURRENT_DATE
  UNION
  SELECT
    prep_crm_task.task_id                      AS activity_id,
    prep_crm_task.dim_crm_user_id,
    prep_crm_task.dim_crm_opportunity_id,
    prep_crm_task.dim_crm_account_id,
    prep_crm_task.sfdc_record_id,
 --   prep_crm_task.dim_crm_person_id,
    NULL                                        AS booked_by_user_id,
    DATE(prep_crm_task.task_completed_date)     AS activity_date,
    prep_date.day_of_fiscal_quarter_normalised  AS activity_day_of_fiscal_quarter,
    prep_date.fiscal_quarter_name_fy            AS activity_fiscal_quarter_name,
    prep_crm_task.task_type                    AS activity_type,
    prep_crm_task.task_subtype                 AS activity_subtype
  FROM prep_crm_task
  INNER JOIN sales_dev_opps
    ON prep_crm_task.dim_crm_user_id = sales_dev_opps.sdr_bdr_user_id
  LEFT JOIN prep_date
    ON DATE(prep_crm_task.task_completed_date) = prep_date.date_day
  WHERE activity_date BETWEEN '2023-01-01' AND CURRENT_DATE
--we are restricting the entire datasource to the last 2 years of tasks and opportunities for size purposes, as usually last 2 fiscal years is all that is relevant for analysis.

),

activity_final AS (

  SELECT
    activity_base.activity_id,
    COALESCE(activity_base.booked_by_user_id, activity_base.dim_crm_user_id)                              AS dim_crm_user_id,
    prep_crm_person.dim_crm_person_id,
    COALESCE(prep_crm_person.sfdc_record_id, activity_base.sfdc_record_id)                                AS sfdc_record_id,
    COALESCE(prep_crm_person.dim_crm_account_id, activity_base.dim_crm_account_id)                        AS dim_crm_account_id,
    activity_base.activity_date::DATE                                                                     AS activity_date,
    activity_base.activity_day_of_fiscal_quarter,
    activity_base.activity_fiscal_quarter_name,
    activity_base.activity_type,
    activity_base.activity_subtype
  FROM activity_base
  LEFT JOIN merged_person_base
    ON activity_base.sfdc_record_id = merged_person_base.original_lead_id
  LEFT JOIN prep_crm_person
    ON COALESCE(merged_person_base.sfdc_record_id, activity_base.sfdc_record_id) = prep_crm_person.sfdc_record_id

),

last_activity_base AS (
  SELECT 
    activity_final.sfdc_record_id,
    MAX(activity_final.activity_date)                                                                                      AS last_sales_dev_activity_date
  FROM
    activity_final   
    {{ dbt_utils.group_by(1) }} 
),

opp_to_lead AS (

  SELECT
    sales_dev_opps.*,
    merged_person_base.dim_crm_person_id                                                                                   AS converted_person_id,
    contacts_on_opps.dim_crm_person_id                                                                                     AS contact_person_id,
    activity_final.dim_crm_person_id                                                                                       AS activity_person_id,
    COALESCE(merged_person_base.dim_crm_person_id, contacts_on_opps.dim_crm_person_id, activity_final.dim_crm_person_id)   AS waterfall_person_id,
    IFNULL(DATEDIFF(DAY, activity_final.activity_date, sales_dev_opps.stage_1_discovery_date), 0)                          AS activity_to_sao_days
  FROM sales_dev_opps
  LEFT JOIN merged_person_base
    ON sales_dev_opps.dim_crm_opportunity_id = merged_person_base.dim_crm_opportunity_id
  LEFT JOIN contacts_on_opps
    ON sales_dev_opps.dim_crm_opportunity_id = contacts_on_opps.dim_crm_opportunity_id
  LEFT JOIN activity_final
    ON sales_dev_opps.dim_crm_account_id = activity_final.dim_crm_account_id
      AND sales_dev_opps.stage_1_discovery_date >= activity_final.activity_date
      AND sales_dev_opps.sdr_bdr_user_id = activity_final.dim_crm_user_id
  WHERE 
    activity_to_sao_days BETWEEN 0 and 90
),

conversion_base AS (
    SELECT DISTINCT --Necessary due to 1:many join on the opp to lead due to multiple activities in the period
      dim_crm_opportunity_id,
      dim_crm_account_id,
      crm_business_dev_rep_id,
      crm_sales_dev_rep_id,
      sdr_bdr_user_id,
      waterfall_person_id AS dim_crm_person_id,
      arr_created_date,
      stage_1_discovery_date
    FROM 
      opp_to_lead

),

final AS (
    SELECT 
      prep_crm_person.dim_crm_person_id,
      conversion_base.dim_crm_opportunity_id,
      conversion_base.dim_crm_account_id,
      conversion_base.crm_business_dev_rep_id,
      conversion_base.crm_sales_dev_rep_id,
      IFF(conversion_base.dim_crm_person_id IS NOT NULL, TRUE, FALSE) AS is_sales_dev_converted,
      last_activity_base.last_sales_dev_activity_date
    FROM 
      prep_crm_person
    LEFT JOIN conversion_base 
      ON prep_crm_person.dim_crm_person_id = conversion_base.dim_crm_person_id 
    LEFT JOIN last_activity_base 
      ON prep_crm_person.sfdc_record_id = last_activity_base.sfdc_record_id
)

SELECT 
  *
FROM 
  final 