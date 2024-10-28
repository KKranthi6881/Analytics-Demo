WITH

dim_crm_user AS
(
SELECT * FROM common.dim_crm_user
),

fct_team_member_absence AS
(
SELECT *
FROM PROD.COMMON.FCT_TEAM_MEMBER_ABSENCE
),

wk_sales_gds_cases AS (

WITH prep_crm_case AS
(
SELECT * FROM common_prep.prep_crm_case
),

dim_crm_user AS
(
SELECT * FROM common.dim_crm_user
),

dim_date AS
(
SELECT * FROM common.dim_date
),

mart_crm_task AS
(
SELECT *
  FROM prod.common_mart_sales.mart_crm_task
),

case_data AS (
  SELECT

    CASE WHEN prep_crm_case.subject LIKE 'Multiyear Renewal%' THEN 'Multiyear Renewal'
      WHEN prep_crm_case.subject LIKE 'EOA Renewal%' THEN 'EOA Renewal'
      WHEN prep_crm_case.subject LIKE 'PO Required%' THEN 'PO Required'
      WHEN prep_crm_case.subject LIKE 'Auto-Renewal Will Fail%' THEN 'Auto-Renewal Will Fail'
      WHEN prep_crm_case.subject LIKE 'Overdue Renewal%' THEN 'Overdue Renewal'
      WHEN prep_crm_case.subject LIKE 'Auto-Renew Recently Turned Off%' THEN 'Auto-Renew Recently Turned Off'
      WHEN prep_crm_case.subject LIKE 'Failed QSR%' THEN 'Failed QSR' ELSE prep_crm_case.subject
    END                         AS case_trigger,
    prep_crm_case.* EXCLUDE (created_by, updated_by, model_created_date, model_updated_date, dbt_created_at, dbt_updated_at)
    ,
    dim_crm_user.user_name      AS case_owner_name,
    dim_crm_user.department     AS case_department,
    dim_crm_user.team,
    dim_crm_user.manager_name,
    dim_crm_user.user_role_name AS case_user_role_name,
    dim_crm_user.user_role_type
  FROM prep_crm_case
  LEFT JOIN dim_crm_user ON prep_crm_case.dim_crm_user_id = dim_crm_user.dim_crm_user_id

  WHERE
    prep_crm_case.record_type_id = '0128X000001pPRkQAM'
    AND prep_crm_case.created_date >= '2024-02-01'
--and sfdc_case.is_closed
-- and (sfdc_case.reason not like '%Spam%' or reason is null)
),

task_data_prep AS (
  SELECT
    task.task_id,
    task.task_status,
    IFF(task.dim_crm_account_id LIKE '6bb%', NULL, task.dim_crm_account_id)              AS dim_crm_account_id,
    task.dim_crm_user_id,
    task.dim_crm_person_id,
    task.task_subject,
    CASE WHEN LOWER(task.task_subject) LIKE '%email%' THEN 'Email'
      WHEN LOWER(task.task_subject) LIKE '%call%' THEN 'Call'
      WHEN LOWER(task.task_subject) LIKE '%linkedin%' THEN 'LinkedIn'
      WHEN LOWER(task.task_subject) LIKE '%inmail%' THEN 'LinkedIn'
      WHEN LOWER(task.task_subject) LIKE '%sales navigator%' THEN 'LinkedIn'
      WHEN LOWER(task.task_subject) LIKE '%drift%' THEN 'Chat'
      WHEN LOWER(task.task_subject) LIKE '%chat%' THEN 'Chat'
      ELSE
        task.task_type
    END                                                                                  AS type,
    CASE WHEN task.task_subject LIKE '%Outreach%' AND task.task_subject NOT LIKE '%Advanced Outreach%' THEN 'Outreach'
      WHEN task.task_subject LIKE '%Clari%' THEN 'Clari'
      WHEN task.task_subject LIKE '%Conversica%' THEN 'Conversica'
      ELSE 'Other'
    END                                                                                  AS outreach_clari_flag,
    task.task_created_date,
    task.task_created_by_id,

    --This is looking for either inbound emails (indicating they are FROM a customer) or completed phone calls

    CASE WHEN outreach_clari_flag = 'Outreach' AND (task.task_subject LIKE '%[Out]%' OR task.task_subject LIKE '%utbound%') THEN 'Outbound'
      WHEN outreach_clari_flag = 'Outreach' AND (task.task_subject LIKE '%[In]%' OR task.task_subject LIKE '%nbound%') THEN 'Inbound'
      ELSE 'Other'
    END                                                                                  AS inbound_outbound_flag,
    COALESCE ((
      inbound_outbound_flag = 'Outbound' AND task.task_subject LIKE '%Answered%' AND task.task_subject NOT LIKE '%Not Answer%'
      AND task.task_subject NOT LIKE '%No Answer%'
    ) OR (LOWER(task.task_subject) LIKE '%call%' AND task.task_subject NOT LIKE '%Outreach%' AND task.task_status = 'Completed'
    ), FALSE)                                                                            AS outbound_answered_flag,
    task.task_date,
    CASE WHEN task.task_created_by_id LIKE '0054M000003Tqub%' THEN 'Outreach'
      WHEN task.task_created_by_id NOT LIKE '0054M000003Tqub%' AND task.task_subject LIKE '%GitLab Transactions%' THEN 'Post-Purchase'
      WHEN task.task_created_by_id NOT LIKE '0054M000003Tqub%' AND task.task_subject LIKE '%Was Sent Email%' THEN 'SFDC Marketing Email Send'
      WHEN task.task_created_by_id NOT LIKE '0054M000003Tqub%' AND task.task_subject LIKE '%Your GitLab License%' THEN 'Post-Purchase'
      WHEN task.task_created_by_id NOT LIKE '0054M000003Tqub%' AND task.task_subject LIKE '%Advanced Outreach%' THEN 'Gainsight Marketing Email Send'
      WHEN task.task_created_by_id NOT LIKE '0054M000003Tqub%' AND task.task_subject LIKE '%Filled Out Form%' THEN 'Marketo Form Fill'
      WHEN task.task_created_by_id NOT LIKE '0054M000003Tqub%' AND task.task_subject LIKE '%Conversation in Drift%' THEN 'Drift'
      WHEN task.task_created_by_id NOT LIKE '0054M000003Tqub%' AND task.task_subject LIKE '%Opened Email%' THEN 'Marketing Email Opened'
      WHEN task.task_created_by_id NOT LIKE '0054M000003Tqub%' AND task.task_subject LIKE '%Sales Navigator%' THEN 'Sales Navigator'
      WHEN task.task_created_by_id NOT LIKE '0054M000003Tqub%' AND task.task_subject LIKE '%Clari - Email%' THEN 'Clari Email'
      ELSE
        'Other'
    END                                                                                  AS task_type,

    user.user_name                                                                       AS task_user_name,
    CASE WHEN user.department LIKE '%arketin%' THEN 'Marketing' ELSE user.department END AS department,
    user.is_active,
    user.crm_user_sales_segment,
    user.crm_user_geo,
    user.crm_user_region,
    user.crm_user_area,
    user.crm_user_business_unit,
    user.user_role_name
  FROM
    mart_crm_task AS task
  INNER JOIN dim_crm_user AS user ON task.dim_crm_user_id = user.dim_crm_user_id
  WHERE
    task.dim_crm_user_id IS NOT NULL
    AND
    task.is_deleted = FALSE
    AND task.task_date >= '2024-02-01'
    AND task.task_status = 'Completed'
),

task_data AS (
  SELECT * FROM
    task_data_prep


  WHERE --(outreach_clari_flag = 'Outreach' or task_created_by_id = dim_crm_user_id)
    --and outreach_clari_flag <> 'Other'
    --and 
    (
      user_role_name LIKE ANY ('%AE%', '%SDR%', '%BDR%', '%Advocate%')
      OR crm_user_sales_segment = 'SMB'
    )
),

-- lead_account_ids AS (
-- SELECT dim_crm_account_id, sfdc_record_id, dim_crm_person_id
-- FROM PROD.COMMON_MART_MARKETING.MART_CRM_PERSON
-- where sfdc_record_type = 'lead'
-- and dim_crm_account_id is not null
-- )

-- SELECT
-- lead_account_ids.dim_crm_account_id AS lead_account_id,
-- task_data.* exclude dim_crm_account_id,
-- coalesce(task_data.dim_crm_account_id,lead_account_id) AS dim_crm_account_id_prep,
-- dim_crm_account_id_prep AS dim_crm_account_id

-- FROM task_data
-- left join lead_account_ids on task_data.dim_crm_person_id = lead_account_ids.dim_crm_person_id
-- where dim_crm_account_id_prep is not null
-- )
-- ,
case_task_summary_data AS (
  SELECT
    case_data.case_id                                                                                 AS case_task_summary_id,

    LISTAGG(DISTINCT task_data.task_id, ', ')
      AS case_task_id_list,

    COUNT(DISTINCT CASE WHEN task_data.inbound_outbound_flag = 'Inbound' THEN task_data.task_id END)  AS inbound_email_count,
    COUNT(DISTINCT CASE WHEN task_data.outbound_answered_flag THEN task_data.task_id END)             AS completed_call_count,
    COUNT(DISTINCT CASE WHEN task_data.inbound_outbound_flag = 'Outbound' THEN task_data.task_id END) AS outbound_email_count,
    COALESCE (inbound_email_count > 0, FALSE)                                                         AS task_inbound_flag,
    COALESCE (completed_call_count > 0, FALSE)                                                        AS task_completed_call_flag,
    COALESCE (outbound_email_count > 0, FALSE)                                                        AS task_outbound_flag,
    COUNT(DISTINCT task_data.task_id)                                                                 AS completed_task_count,
    MIN(DATEDIFF('day', case_data.created_date, task_data.task_date))                                 AS days_to_first_task,
    MIN(DATEDIFF('day', task_data.task_date, CURRENT_DATE))                                           AS days_since_last_task

  FROM case_data
  LEFT JOIN task_data
    ON
      case_data.dim_crm_account_id = task_data.dim_crm_account_id
      AND
      task_data.task_date::DATE >= case_data.created_date::DATE
      AND (task_data.task_date::DATE <= case_data.closed_date::DATE OR case_data.closed_date IS NULL)
  --where case_data.account_id is not null
  GROUP BY 1
)

  SELECT
    case_data.*,
    case_task_summary_data.* EXCLUDE (case_task_summary_id)

  FROM
    case_data
  LEFT JOIN
    case_task_summary_data ON case_data.case_id = case_task_summary_data.case_task_summary_id


),

wk_sales_gds_account_snapshots AS (
SELECT * FROM PROD.RESTRICTED_SAFE_WORKSPACE_SALES.WK_SALES_GDS_ACCOUNT_SNAPSHOTS
where 
gds_account_flag
and snapshot_date = dateadd('day',-1,current_date)
and is_deleted = False
),

wk_sales_gds_opportunities AS (
SELECT * FROM PROD.RESTRICTED_SAFE_WORKSPACE_SALES.WK_SALES_GDS_OPPORTUNITIES
),

--wk_sales_gds_account_snapshots AS (
--SELECT * FROM --PROD.RESTRICTED_SAFE_WORKSPACE_SALES.WK_SALES_GDS_ACCOUNT_SNAPSHOTS
--where snapshot_date = dateadd('day',-1,current_date)
--),

dim_subscription AS (
SELECT * FROM PROD.COMMON.DIM_SUBSCRIPTION
),

SMB_advocates AS (
SELECT 
case when user_name in ('Katie Wilkinson','Matthew Wyman Jr','Amanda Shim','Erica Wilson','Joseph Hudson','Rasheed Power','Ellie Hickson','Luis Hernandez Calixto','Barbara Schreuder','Tom Elliott','Sarah Van Damme','Bastien Escudé','Hugo Barennes','Emma Szász','Nga Nguyen','Corey Lund','Devon Speth','Arthur Gabor','Deepika Raj') then true else false end AS advocate_flag
,
*
FROM dim_crm_user
WHERE 
(CRM_USER_SALES_SEGMENT = 'SMB' or user_name like '%SMB Sales' or title like '%SMB%')
and is_active
and user_name not in ('Sales Admin [DO NOT CHATTER THIS USER]','System','Automated Process','Platform Integration User')
--and user_name like '%SMB%'
and ((title not like '%Manager%' and title not like '%VP%') or title is null)
),

current_leave AS
(
SELECT distinct employee_id FROM 
fct_team_member_absence
where current_date >= fct_team_member_absence.absence_start
and current_date <= fct_team_member_absence.absence_end
),

team_totals AS
(
SELECT 
distinct
count(distinct case when manager_name = 'Taylor Lund' then employee_number else null end) AS amer_count,
count(distinct case when manager_name = 'Miguel Nunes' then employee_number else null end)  AS emea_count
FROM smb_advocates 
left join current_leave
on smb_advocates.employee_number = current_leave.employee_id
where advocate_flag
and current_leave.employee_id is null
),

case_summary_prep AS (
SELECT
dim_crm_account_id,
count(distinct case when is_closed = False and subject not like '%High Value%' then case_id else null end) AS open_nonhva_case_count,
count(distinct case when is_closed then case_id else null end) AS closed_case_count,
count(distinct case when is_closed and status = 'Closed: Resolved' then case_id else null end) AS resolved_case_count,
max(created_date)::DATE AS most_recent_case_created_date,
max(closed_date)::DATE AS most_recent_case_closed_date,
max(case when is_closed and status = 'Closed: Resolved' then closed_date else null end)::DATE AS most_recent_case_resolved_date
FROM wk_sales_gds_cases
where spam_checkbox = 0
and status not like '%Duplicate%'
group by 1
),

case_summary_trigger_prep AS (
SELECT
dim_crm_account_id,
case when case_trigger like '%2024%' then 
trim(left(case_trigger,charindex('2024',case_trigger)-1))
else coalesce(case_trigger,subject,'No subject or trigger') end
as trigger_clean,
count(distinct case when is_closed = False then case_id else null end) over(partition by dim_crm_account_id, trigger_clean) AS open_case_count,
count(distinct case when is_closed then case_id else null end) over(partition by dim_crm_account_id, trigger_clean) AS closed_case_count,
count(distinct case when is_closed and status = 'Closed: Resolved' then case_id else null end) over(partition by dim_crm_account_id, trigger_clean) AS resolved_case_count,
max(created_date) over(partition by dim_crm_account_id, trigger_clean)::DATE AS most_recent_case_created_date,
max(closed_date) over(partition by dim_crm_account_id, trigger_clean)::DATE AS most_recent_case_closed_date,
max(case when is_closed and status = 'Closed: Resolved' then closed_date else null end) over(partition by dim_crm_account_id, trigger_clean)::DATE AS most_recent_case_resolved_date,
first_value(trigger_clean) over(partition by dim_crm_account_id order by created_date desc) AS account_most_recent_created_trigger,
first_value(case when is_closed and status = 'Closed: Resolved' then trigger_clean else null end) over(partition by dim_crm_account_id order by created_date desc) AS account_most_recent_resolved_trigger

FROM wk_sales_gds_cases
where spam_checkbox = 0
and status not like '%Duplicate%'
and dim_crm_account_id is not null
),

distinct_trigger_summary AS (
SELECT
distinct
dim_crm_account_id,
account_most_recent_created_trigger,
account_most_recent_resolved_trigger
FROM case_summary_trigger_prep
),

--Initial portion of the query gets the case disposition of each GDS account, for later filtering
account_case_summary AS (
SELECT
wk_sales_gds_account_snapshots.*,
case_summary_prep.* EXCLUDE (dim_crm_account_id),
distinct_trigger_summary.* EXCLUDE (dim_crm_account_id)
FROM wk_sales_gds_account_snapshots
left join case_summary_prep
on wk_sales_gds_account_snapshots.dim_crm_account_id = case_summary_prep.dim_crm_account_id
left join distinct_trigger_summary
on wk_sales_gds_account_snapshots.dim_crm_account_id = distinct_trigger_summary.dim_crm_account_id
),

account_case_flags AS (
SELECT 
dateadd('day',-180,current_date) AS current_date_180_days,
dateadd('day',-90,current_date) AS current_date_90_days,
dateadd('day',-60,current_date) AS current_date_60_days,
dateadd('day',-30,current_date) AS current_date_30_days,

account_case_summary.*,
coalesce(high_value_case_id is not null,FALSE) AS has_high_value_case,
coalesce(most_recent_case_resolved_date >= current_date_180_days, FALSE) AS has_resolved_case_last_180,
coalesce(most_recent_case_resolved_date >= current_date_90_days, FALSE) AS has_resolved_case_last_90,
coalesce(most_recent_case_resolved_date >= current_date_60_days, FALSE) AS has_resolved_case_last_60,
coalesce(most_recent_case_resolved_date >= current_date_30_days, FALSE) AS has_resolved_case_last_30,
coalesce(open_nonhva_case_count > 0, FALSE) AS has_open_non_highvalue_cases

FROM account_case_summary

),

opportunity_renewal_prep AS
(
SELECT
*,
rank() over(partition by dim_crm_account_id order by close_date ASc) AS close_date_rank_order
FROM wk_sales_gds_opportunities
where sales_type = 'Renewal'
and is_closed = False
and close_date > current_date
and arr_basis_for_clari > 0
),

opportunity_renewal_output AS
(
SELECT
*
FROM opportunity_renewal_prep
where close_date_rank_order = 1
),

opportunity_growth_prep AS
(
SELECT
*,
rank() over(partition by dim_crm_account_id order by close_date desc) AS close_date_rank_order,
rank() over(partition by dim_crm_account_id, close_date order by net_arr desc) AS close_date_multiple_narr_order
FROM wk_sales_gds_opportunities
where sales_type = 'Add-On Business'
and is_closed
and is_won
and net_arr > 0
),

opportunity_growth_output AS
(
SELECT
*
FROM opportunity_growth_prep
where close_date_rank_order = 1 
and close_date_multiple_narr_order = 1
),

subscription_prep AS (
SELECT
* ,
max(subscription_version) over (partition by subscription_name order by subscription_version desc) AS latest_version,
max(case when dim_crm_opportunity_id_current_open_renewal is not null then subscription_version else null end)  over (partition by subscription_name order by subscription_version desc) AS latest_version_with_open_renewal
FROM dim_subscription
qualify (
dim_crm_opportunity_id_current_open_renewal is not null and subscription_version = latest_version_with_open_renewal)
or
subscription_version = latest_version
)

--SELECT * FROM opportunity_renewal_output order by 2

SELECT 
account_case_flags.*, 
opportunity_renewal_output.dim_crm_opportunity_id AS dim_crm_opportunity_id_next_renewal,
opportunity_renewal_output.close_date AS close_date_next_renewal,
opportunity_renewal_output.arr_basis_for_clari AS arr_basis_next_renewal,
opportunity_growth_output.dim_crm_opportunity_id AS dim_crm_opportunity_id_most_recent_growth,
opportunity_growth_output.close_date AS close_date_most_recent_growth,
opportunity_growth_output.net_arr AS net_arr_most_recent_growth,
subscription_prep.dim_subscription_id AS sub_subscription_id, 
subscription_prep.dim_subscription_id_original AS sub_subscription_id_original,
subscription_prep.subscription_status, 
subscription_prep.term_start_date AS current_subscription_start_date,
subscription_prep.term_end_date AS current_subscription_end_date,
DATEDIFF('day', subscription_prep.term_start_date, current_date) AS days_into_current_subscription,
subscription_prep.turn_on_auto_renewal,
subscription_prep.turn_on_seat_reconciliation,
case when crm_account_owner = 'EMEA SMB Sales' or crm_account_owner = 'APAC SMB Sales' then 'Miguel Nunes'
else 'Taylor Lund' end AS manager_name_for_join,
case when crm_account_owner = 'EMEA SMB Sales' or crm_account_owner = 'APAC SMB Sales' then 'EMEA'
else 'AMER' end AS team_name_for_join,
amer_count,
emea_count,
random() AS random_seed
FROM account_case_flags
left join team_totals
left join opportunity_renewal_output
on account_case_flags.dim_crm_account_id = opportunity_renewal_output.dim_crm_account_id 
left join opportunity_growth_output
on account_case_flags.dim_crm_account_id = opportunity_growth_output.dim_crm_account_id 
LEFT JOIN subscription_prep
    ON opportunity_renewal_output.dim_crm_opportunity_id = subscription_prep.dim_crm_opportunity_id_current_open_renewal
or (opportunity_growth_output.dim_crm_opportunity_id = subscription_prep.dim_crm_opportunity_id and subscription_prep.dim_crm_opportunity_id_current_open_renewal is null)

-- where 
-- account_case_flags.carr_this_account > 0
-- and sub_subscription_id is null
-- and churn_close_date is null
-- order by carr_this_account desc

--SELECT * FROM dim_subscription where dim_crm_account_id = '0014M00001ldaZ7QAI'