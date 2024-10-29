WITH

dim_crm_user AS
(
SELECT * FROM common.dim_crm_user
),

mart_arr_all as 
(select * from PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_ARR_all
),

billing_accounts AS (
  SELECT DISTINCT
    dim_crm_account_id,
    po_required
  FROM common.dim_billing_account WHERE po_required = 'YES'
),

qsr_failed_one AS (
  SELECT DISTINCT
    dim_crm_account_id,
    dim_crm_opportunity_id,
    COALESCE(CONTAINS(LOWER(subject), 'failed qsr'), FALSE) AS qsr_failed_last_75
  FROM PROD.COMMON_PREP.PREP_CRM_CASE
  WHERE record_type_id IN ('0128X000001pPRkQAM')
    AND CONTAINS(LOWER(subject), 'failed qsr')
),

qsr_failed_last_75 AS (
  SELECT DISTINCT
    dim_crm_account_id,
    dim_crm_opportunity_id,
    TRUE AS qsr_failed_last_75
  FROM qsr_failed_one
  WHERE qsr_failed_last_75
),

auto_renew_will_fail_one AS (
  SELECT
    dim_crm_account_id,
    dim_subscription_id,
    product_rate_plan_name,
    subscription_end_month                                                    AS auto_renewal_sub_end_month,
    turn_on_auto_renewal,
    COUNT(DISTINCT product_tier_name) OVER (PARTITION BY dim_subscription_id) AS sub_prod_count
  FROM PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_ARR
  WHERE (arr_month = DATE_TRUNC('month', CURRENT_DATE()) OR arr_month = DATE_TRUNC('month', CURRENT_DATE - INTERVAL '1 month'))
    --and parent_crm_account_sales_segment = 'SMB'
    AND LOWER(product_tier_name) NOT LIKE '%storage%'
    AND turn_on_auto_renewal = 'Yes'
  QUALIFY sub_prod_count > 1
),

auto_renew_will_fail AS (
  SELECT DISTINCT
    dim_crm_account_id,
    dim_subscription_id
  FROM auto_renew_will_fail_one
),

--Pulls existing Duo Trial lead cases
existing_duo_trial AS (
  SELECT dim_crm_account_id
  FROM PROD.COMMON_PREP.PREP_CRM_CASE
  WHERE record_type_id IN ('0128X000001pPRkQAM')
    AND subject = 'Duo Trial Started'
),

--Identifies which subscriptions have Duo on them
duo_on_sub AS (
  SELECT DISTINCT
    dim_crm_account_id,
    dim_subscription_id,
    product_rate_plan_name,
    subscription_end_month                                          AS auto_renewal_sub_end_month,
    turn_on_auto_renewal,
    COALESCE(CONTAINS(LOWER(product_rate_plan_name), 'duo'), FALSE) AS duo_flag
  --arr_month,
  --max(arr_month) over(partition by dim_subscription_id) as latest_arr_month
  FROM mart_arr_all
  WHERE (arr_month = DATE_TRUNC('month', CURRENT_DATE()) OR arr_month = DATE_TRUNC('month', CURRENT_DATE - INTERVAL '1 month'))
    AND duo_flag = TRUE
),

fct_team_member_absence AS
(
SELECT *
FROM PROD.COMMON.FCT_TEAM_MEMBER_ABSENCE
),

wk_sales_gds_cases AS (
  SELECT * FROM PROD.RESTRICTED_SAFE_WORKSPACE_SALES.WK_SALES_GDS_CASES
),

wk_sales_gds_account_snapshots AS (
SELECT * FROM PROD.RESTRICTED_SAFE_WORKSPACE_SALES.WK_SALES_GDS_ACCOUNT_SNAPSHOTS
WHERE 
gds_account_flag
AND snapshot_date = DATEADD('day',-1,current_date)
AND is_deleted = False
),

-- mart_arr as (
-- SELECT mart_arr.*
-- FROM "PROD"."RESTRICTED_SAFE_COMMON_MART_SALES"."MART_ARR_ALL" "MART_ARR"
-- INNER JOIN wk_sales_gds_account_snapshots 
-- on mart_arr.dim_crm_account_id = wk_sales_gds_account_snapshots.dim_crm_account_id
-- where mart_arr.arr_month = date_trunc('month',current_date)
-- ),

-- mart_product_usage_paid_user_metrics_monthly as (
--   SELECT MART_PRODUCT_USAGE_PAID_USER_METRICS_MONTHLY.*
-- FROM COMMON_MART_PRODUCT.MART_PRODUCT_USAGE_PAID_USER_METRICS_MONTHLY
-- INNER JOIN wk_sales_gds_account_snapshots 
-- on MART_PRODUCT_USAGE_PAID_USER_METRICS_MONTHLY.dim_crm_account_id = wk_sales_gds_account_snapshots.dim_crm_account_id
-- where MART_PRODUCT_USAGE_PAID_USER_METRICS_MONTHLY.is_latest_data
-- ),

wk_sales_gds_opportunities AS (
SELECT * FROM PROD.RESTRICTED_SAFE_WORKSPACE_SALES.WK_SALES_GDS_OPPORTUNITIES
),

smb_only_opportunities as (
  select * from restricted_safe_workspace_sales.wk_sales_gds_opportunities
where
fiscal_year >= 2024
and report_segment = 'SMB'
),

ultimate AS (
  SELECT DISTINCT
    dim_crm_account_id,
    arr_month,
    MAX(arr_month) OVER (PARTITION BY dim_crm_account_id ORDER BY arr_month DESC) AS last_ultimate_arr_month
  FROM mart_arr_all
  WHERE product_tier_name LIKE '%Ultimate%'
    AND arr > 0
qualify (arr_month = last_ultimate_arr_month and arr_month <= date_trunc('month',current_date))
or (last_ultimate_arr_month > date_trunc('month',current_date) and arr_month = date_trunc('month',current_date))
),

free_promo AS (
  SELECT DISTINCT dim_crm_account_id
  FROM PROD.RESTRICTED_SAFE_COMMON_MART_SALES.MART_CHARGE
  WHERE subscription_start_date >= '2023-02-01'
    AND rate_plan_charge_description = 'fo-discount-70-percent'
),

dim_subscription AS (
SELECT * FROM PROD.COMMON.DIM_SUBSCRIPTION
),

SMB_advocates AS (
SELECT 
case WHEN user_name IN ('Katie Wilkinson','Matthew Wyman Jr','Amanda Shim','Erica Wilson','Joseph Hudson','Rasheed Power','Ellie Hickson','Luis Hernandez Calixto','Barbara Schreuder','Tom Elliott','Sarah Van Damme','Bastien Escudé','Hugo Barennes','Emma Szász','Nga Nguyen','Corey Lund','Devon Speth','Arthur Gabor','Deepika Raj') THEN true ELSE false END AS advocate_flag
,
*
FROM dim_crm_user
WHERE 
(CRM_USER_SALES_SEGMENT = 'SMB' OR user_name LIKE '%SMB Sales' OR title LIKE '%SMB%')
AND is_active
AND user_name NOT IN ('Sales Admin [DO NOT CHATTER THIS USER]','System','Automated Process','Platform Integration User')
--AND user_name LIKE '%SMB%'
AND ((title NOT LIKE '%Manager%' AND title NOT LIKE '%VP%') OR title IS NULL )
),

current_leave AS
(
SELECT DISTINCT  employee_id FROM 
fct_team_member_absence
WHERE current_date >= fct_team_member_absence.absence_start
AND current_date <= fct_team_member_absence.absence_end
),

team_totals AS
(
SELECT 
DISTINCT 
COUNT(DISTINCT  CASE WHEN manager_name = 'Taylor Lund' THEN employee_number ELSE NULL  END) AS amer_count,
COUNT(DISTINCT  CASE WHEN manager_name = 'Miguel Nunes' THEN employee_number ELSE NULL  END)  AS emea_count
FROM smb_advocates 
left join current_leave
on smb_advocates.employee_number = current_leave.employee_id
WHERE advocate_flag
AND current_leave.employee_id IS NULL 
),

case_summary_prep AS (
SELECT
dim_crm_account_id,
COUNT(DISTINCT  CASE WHEN is_closed = False AND subject NOT LIKE '%High Value%' THEN case_id ELSE NULL  END) AS open_nonhva_case_count,
COUNT(DISTINCT  CASE WHEN is_closed THEN case_id ELSE NULL  END) AS closed_case_count,
COUNT(DISTINCT  CASE WHEN is_closed AND status = 'Closed: Resolved' THEN case_id ELSE NULL  END) AS resolved_case_count,
MAX(created_date)::DATE AS most_recent_case_created_date,
MAX(closed_date)::DATE AS most_recent_case_closed_date,
MAX(case WHEN is_closed AND status = 'Closed: Resolved' THEN closed_date ELSE NULL  END)::DATE AS most_recent_case_resolved_date
FROM wk_sales_gds_cases
WHERE spam_checkbox = 0
AND status NOT LIKE '%Duplicate%'
group by 1
),

case_summary_trigger_prep AS (
SELECT
dim_crm_account_id,
CASE WHEN case_trigger LIKE '%2024%' THEN 
TRIM(LEFT(case_trigger,CHARINDEX('2024',case_trigger)-1))
ELSE COALESCE(case_trigger,subject,'No subject OR trigger') END
AS trigger_clean,
COUNT(DISTINCT  CASE WHEN is_closed = False THEN case_id ELSE NULL  END) OVER(PARTITION BY dim_crm_account_id, trigger_clean) AS open_case_count,
COUNT(DISTINCT  CASE WHEN is_closed THEN case_id ELSE NULL  END) OVER(PARTITION BY dim_crm_account_id, trigger_clean) AS closed_case_count,
COUNT(DISTINCT  CASE WHEN is_closed AND status = 'Closed: Resolved' THEN case_id ELSE NULL  END) OVER(PARTITION BY dim_crm_account_id, trigger_clean) AS resolved_case_count,
MAX(created_date) OVER(PARTITION BY dim_crm_account_id, trigger_clean)::DATE AS most_recent_case_created_date,
MAX(closed_date) OVER(PARTITION BY dim_crm_account_id, trigger_clean)::DATE AS most_recent_case_closed_date,
MAX(CASE WHEN is_closed AND status = 'Closed: Resolved' THEN closed_date ELSE NULL  END) OVER(PARTITION BY dim_crm_account_id, trigger_clean)::DATE AS most_recent_case_resolved_date,
FIRST_VALUE(trigger_clean) OVER(PARTITION BY dim_crm_account_id ORDER BY created_date DESC) AS account_most_recent_created_trigger,
FIRST_VALUE(CASE WHEN is_closed AND status = 'Closed: Resolved' THEN trigger_clean ELSE NULL  END) OVER(PARTITION BY dim_crm_account_id ORDER BY created_date DESC) AS account_most_recent_resolved_trigger

FROM wk_sales_gds_cases
WHERE spam_checkbox = 0
AND status NOT LIKE '%Duplicate%'
AND dim_crm_account_id IS NOT NULL 
),

case_trigger_summary AS (
SELECT
DISTINCT 
dim_crm_account_id,
account_most_recent_created_trigger,
account_most_recent_resolved_trigger
FROM case_summary_trigger_prep
),

--Initial portion of the query gets the CASE disposition of each GDS account, for later filtering
account_case_summary AS (
SELECT
wk_sales_gds_account_snapshots.*,
case_summary_prep.* EXCLUDE (dim_crm_account_id),
case_trigger_summary.* EXCLUDE (dim_crm_account_id)
FROM wk_sales_gds_account_snapshots
left join case_summary_prep
on wk_sales_gds_account_snapshots.dim_crm_account_id = case_summary_prep.dim_crm_account_id
left join case_trigger_summary
on wk_sales_gds_account_snapshots.dim_crm_account_id = case_trigger_summary.dim_crm_account_id
),

account_case_flags AS (
SELECT 
DATEADD('day',-180,current_date) AS current_date_180_days,
DATEADD('day',-90,current_date) AS current_date_90_days,
DATEADD('day',-60,current_date) AS current_date_60_days,
DATEADD('day',-30,current_date) AS current_date_30_days,

account_case_summary.*,
COALESCE(high_value_case_id IS NOT NULL ,FALSE) AS has_high_value_case,
COALESCE(most_recent_case_resolved_date >= current_date_180_days, FALSE) AS has_resolved_case_last_180,
COALESCE(most_recent_case_resolved_date >= current_date_90_days, FALSE) AS has_resolved_case_last_90,
COALESCE(most_recent_case_resolved_date >= current_date_60_days, FALSE) AS has_resolved_case_last_60,
COALESCE(most_recent_case_resolved_date >= current_date_30_days, FALSE) AS has_resolved_case_last_30,
COALESCE(open_nonhva_case_count > 0, FALSE) AS has_open_non_highvalue_cases

FROM account_case_summary

),

opportunity_renewal_prep AS
(
SELECT
*,
rank() OVER(PARTITION BY dim_crm_account_id ORDER BY close_date ASC) AS close_date_rank_order
FROM wk_sales_gds_opportunities
WHERE sales_type = 'Renewal'
AND is_closed = False
AND close_date > current_date
AND arr_basis_for_clari > 0
),

opportunity_renewal_output AS
(
SELECT
DISTINCT
*
FROM opportunity_renewal_prep
WHERE close_date_rank_order = 1
),

opportunity_growth_prep AS
(
SELECT
*,
rank() OVER(PARTITION BY dim_crm_account_id ORDER BY close_date DESC) AS close_date_rank_order,
rank() OVER(PARTITION BY dim_crm_account_id, close_date ORDER BY net_arr DESC) AS close_date_multiple_narr_order
FROM wk_sales_gds_opportunities
WHERE sales_type = 'Add-On Business'
AND is_closed
AND is_won
AND net_arr > 0
),

opportunity_growth_output AS
(
SELECT
DISTINCT
*
FROM opportunity_growth_prep
WHERE close_date_rank_order = 1 
AND close_date_multiple_narr_order = 1
),

subscription_prep AS (
SELECT
* ,
MAX(subscription_version) over (partition by subscription_name ORDER BY subscription_version DESC) AS latest_version,
MAX(case WHEN dim_crm_opportunity_id_current_open_renewal IS NOT NULL  THEN subscription_version ELSE NULL  END)  over (partition by subscription_name ORDER BY subscription_version DESC) AS latest_version_with_open_renewal
FROM dim_subscription
QUALIFY (
dim_crm_opportunity_id_current_open_renewal IS NOT NULL  AND subscription_version = latest_version_with_open_renewal)
or
subscription_version = latest_version
),

--SELECT * FROM opportunity_renewal_output ORDER BY 2
final_disposition as (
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
case WHEN account_case_flags.crm_account_owner = 'EMEA SMB Sales' OR account_case_flags.crm_account_owner = 'APAC SMB Sales' THEN 'Miguel Nunes'
else 'Taylor Lund' END AS manager_name_for_join,
case WHEN account_case_flags.crm_account_owner = 'EMEA SMB Sales' OR account_case_flags.crm_account_owner = 'APAC SMB Sales' THEN 'EMEA'
else 'AMER' END AS team_name_for_join,
team_totals.amer_count,
team_totals.emea_count,
random() AS random_seed,
COALESCE(free_promo.dim_crm_account_id IS NOT NULL, FALSE)      AS free_promo_flag,
COALESCE(ultimate.dim_crm_account_id IS NOT NULL, FALSE) AS ultimate_customer_flag,
billing_accounts.po_required,
COALESCE(
      auto_renew_will_fail.dim_crm_account_id IS NOT NULL,
      FALSE
    )                                                         AS auto_renew_will_fail_mult_products,
COALESCE(
      duo_on_sub.dim_crm_account_id IS NOT NULL,
      FALSE
    )                                                         AS duo_on_sub_flag,
COALESCE(
      existing_duo_trial.dim_crm_account_id IS NOT NULL,
      FALSE
    )                                                         AS existing_duo_trial_flag
FROM account_case_flags
left join team_totals
left join opportunity_renewal_output
on account_case_flags.dim_crm_account_id = opportunity_renewal_output.dim_crm_account_id 
left join opportunity_growth_output
on account_case_flags.dim_crm_account_id = opportunity_growth_output.dim_crm_account_id 
LEFT JOIN subscription_prep
    ON opportunity_renewal_output.dim_crm_opportunity_id = subscription_prep.dim_crm_opportunity_id_current_open_renewal
or (opportunity_growth_output.dim_crm_opportunity_id = subscription_prep.dim_crm_opportunity_id AND subscription_prep.dim_crm_opportunity_id_current_open_renewal IS NULL )
LEFT JOIN free_promo
    ON account_case_flags.dim_crm_account_id = free_promo.dim_crm_account_id
LEFT JOIN ultimate
    ON account_case_flags.dim_crm_account_id = ultimate.dim_crm_account_id
      AND (ultimate.arr_month = DATE_TRUNC('month', account_case_flags.snapshot_date)
      OR 
      (
      ultimate.last_ultimate_arr_month = dateadd('month', -1, DATE_TRUNC('month', account_case_flags.snapshot_date))
      and ultimate.last_ultimate_arr_month = dateadd('month', -1, DATE_TRUNC('month', current_date))
      ))
LEFT JOIN billing_accounts
    ON account_case_flags.dim_crm_account_id = billing_accounts.dim_crm_account_id
LEFT JOIN qsr_failed_last_75
    ON account_case_flags.dim_crm_account_id = qsr_failed_last_75.dim_crm_account_id
LEFT JOIN auto_renew_will_fail
    ON account_case_flags.dim_crm_account_id = auto_renew_will_fail.dim_crm_account_id
      AND subscription_prep.dim_subscription_id = auto_renew_will_fail.dim_subscription_id
LEFT JOIN existing_duo_trial
    ON account_case_flags.dim_crm_account_id = existing_duo_trial.dim_crm_account_id
  LEFT JOIN duo_on_sub
    ON account_case_flags.dim_crm_account_id = duo_on_sub.dim_crm_account_id
      AND subscription_prep.dim_subscription_id = duo_on_sub.dim_subscription_id
)

SELECT
final_disposition.* --,
-- smb_only_opportunities.*,
-- wk_sales_gds_cases.*,
-- mart_arr.*,
-- mart_product_usage_paid_user_metrics_monthly.*

FROM
final_disposition
-- LEFT JOIN smb_only_opportunities
-- on final_disposition.dim_crm_account_id = smb_only_opportunities.dim_crm_account_id
-- LEFT JOIN wk_sales_gds_cases
-- ON wk_sales_gds_cases.dim_crm_account_id = final_disposition.dim_crm_account_id
-- LEFT JOIN mart_arr
-- ON final_disposition.dim_crm_account_id = mart_arr.dim_crm_account_id
-- LEFT JOIN mart_product_usage_paid_user_metrics_monthly
-- ON mart_arr.dim_subscription_id_original = mart_product_usage_paid_user_metrics_monthly.dim_subscription_id_original
