{{
    config(
        tags=["product", "mnpi_exception"],
        materialized = "table",
        snowflake_warehouse=generate_warehouse_name('XL')
    )
}}

WITH 
daves_sm AS 
(
WITH first_subscription AS (

SELECT
    dim_installation_id,
    ping_created_date_month,
    ping_product_tier,
    latest_subscription_id
FROM {{ ref('mart_ping_instance_metric') }}
WHERE is_last_ping_of_week = TRUE
    AND is_umau = TRUE
    AND is_internal = FALSE
    AND is_paid_subscription = TRUE
    AND latest_subscription_id IS NOT NULL
    AND is_trial = FALSE
QUALIFY ROW_NUMBER() OVER (PARTITION BY dim_installation_id ORDER BY ping_created_date_month) = 1

), first_ping_edition AS (

SELECT
    dim_installation_id,
    ping_edition_product_tier,
    ping_edition AS first_ping_edition
FROM {{ ref('mart_ping_instance') }}
--WHERE is_umau = TRUE
QUALIFY ROW_NUMBER() OVER (PARTITION BY dim_installation_id ORDER BY ping_created_at ASC) = 1

), first_subscription_and_arr AS (

SELECT DISTINCT
    first_subscription.*,
    product_tier_name,
    mart_arr.dim_subscription_id,
    is_landed_arr_first_order
FROM first_subscription
INNER JOIN {{ ref('mart_arr') }}
ON latest_subscription_id = dim_subscription_id
AND is_licensed_user_base_product = TRUE
AND subscription_sales_type = 'Self-Service'
--AND ping_created_date_month = arr_month
AND LOWER(SPLIT_PART(product_tier_name,' - ',2)) = LOWER(ping_product_tier)

), first_week AS (


SELECT
    mart_ping_instance_metric.dim_installation_id,
    dim_crm_account_id,
    ping_deployment_type,
    first_ping_edition,
    MAX(IFF(is_landed_arr_first_order = TRUE, mart_ping_instance_metric.dim_installation_id,NULL))            AS is_landed_first_order,
    MAX(parent_crm_account_sales_segment)                                           AS sales_segment,
    MIN(IFF(is_paid_subscription = TRUE, ping_created_date_week,NULL))              AS first_paid_week,
    MIN(IFF(mart_ping_instance_metric.is_paid_subscription = FALSE AND is_trial = FALSE, ping_created_date_week,NULL))         AS first_free_week,
    MIN(IFF(is_trial = TRUE, ping_created_date_week,NULL))                          AS first_trial_week
FROM {{ ref('mart_ping_instance_metric') }}
INNER JOIN first_ping_edition
    ON first_ping_edition.dim_installation_id = mart_ping_instance_metric.dim_installation_id
LEFT JOIN first_subscription_and_arr
    ON first_subscription_and_arr.dim_installation_id = mart_ping_instance_metric.dim_installation_id
WHERE is_last_ping_of_week = TRUE
    AND is_umau = TRUE
    AND is_internal = FALSE
GROUP BY ALL

--Join in MART ARR

)
SELECT 
first_week.*,
MAX(CASE WHEN ping.dim_installation_id IS NOT NULL THEN TRUE ELSE FALSE END) AS has_team_activation
FROM first_week 
LEFT JOIN {{ ref('mart_ping_instance_metric') }} ping
    ON ping.dim_installation_id = first_week.dim_installation_id
    AND DATEDIFF('day',first_free_week,ping_created_date_week) BETWEEN 0 AND 14
    AND ping.is_last_ping_of_week = TRUE
    AND ((ping.is_smau = TRUE AND ping.stage_name IN ('verify','plan')) OR (ping.metrics_path = 'usage_activity_by_stage_monthly.create.merge_requests'))
    AND ping.is_internal = FALSE
    AND ping.is_paid_subscription = FALSE
    AND ping.is_trial = FALSE
GROUP BY ALL 

), first_subscription AS (

SELECT
    dim_installation_id,
    ping_created_date_month,
    ping_product_tier,
    latest_subscription_id
FROM {{ ref('mart_ping_instance_metric') }}
WHERE is_last_ping_of_week = TRUE
    AND is_umau = TRUE
    AND is_internal = FALSE
    AND is_paid_subscription = TRUE
    AND latest_subscription_id IS NOT NULL
    AND is_trial = FALSE
QUALIFY ROW_NUMBER() OVER (PARTITION BY dim_installation_id ORDER BY ping_created_date_month) = 1

), first_ping_edition AS (

SELECT
    dim_installation_id,
    ping_edition_product_tier,
    ping_edition AS first_ping_edition
FROM {{ ref('mart_ping_instance') }}
--WHERE is_umau = TRUE
QUALIFY ROW_NUMBER() OVER (PARTITION BY dim_installation_id ORDER BY ping_created_at ASC) = 1

), first_subscription_and_arr AS (

SELECT DISTINCT
    first_subscription.*,
    product_tier_name,
    mart_arr.dim_subscription_id,
    is_landed_arr_first_order
FROM first_subscription
INNER JOIN {{ ref('mart_arr') }}
ON latest_subscription_id = dim_subscription_id
AND is_licensed_user_base_product = TRUE
AND subscription_sales_type = 'Self-Service'
--AND ping_created_date_month = arr_month
AND LOWER(SPLIT_PART(product_tier_name,' - ',2)) = LOWER(ping_product_tier)

), first_week AS (


SELECT
    mart_ping_instance_metric.dim_installation_id,
    first_ping_edition,
    MAX(IFF(is_landed_arr_first_order = TRUE, mart_ping_instance_metric.dim_installation_id,NULL))            AS is_landed_first_order,
    MAX(parent_crm_account_sales_segment)                                           AS sales_segment,
    MIN(IFF(is_paid_subscription = TRUE, ping_created_date_week,NULL))              AS first_paid_week,
    MIN(IFF(mart_ping_instance_metric.is_paid_subscription = FALSE AND is_trial = FALSE, ping_created_date_week,NULL))         AS first_free_week,
    MIN(IFF(is_trial = TRUE, ping_created_date_week,NULL))                          AS first_trial_week
FROM {{ ref('mart_ping_instance_metric') }}
INNER JOIN first_ping_edition
    ON first_ping_edition.dim_installation_id = mart_ping_instance_metric.dim_installation_id
LEFT JOIN first_subscription_and_arr
    ON first_subscription_and_arr.dim_installation_id = mart_ping_instance_metric.dim_installation_id
WHERE is_last_ping_of_week = TRUE
    AND is_umau = TRUE
    AND is_internal = FALSE
GROUP BY 1,2

--Join in MART ARR

), trials_prep AS (

SELECT
    first_week.dim_installation_id,
    first_ping_edition,
    first_week.sales_segment,
    DATE_TRUNC('month',first_trial_week) AS trial_month,
    first_trial_week,
    first_paid_week,
    MAX(umau_value) AS umau,
    COUNT(DISTINCT IFF(metric_value > 0, stage_name,NULL)) AS stages_adopted,
    IFF(
        IFNULL(umau,0) >= 3 OR IFNULL(stages_adopted >= 1,0),
        first_week.dim_installation_id,NULL) AS activated_installation_id,
    IFF(DATEDIFF('day',first_trial_week,first_paid_week) BETWEEN 0 AND 75, first_week.dim_installation_id, NULL) AS day_75_conversion_installation_id,
    IFF(day_75_conversion_installation_id IS NOT NULL AND is_landed_first_order IS NOT NULL, first_week.dim_installation_id, NULL) AS day_75_first_order_installation_id,
    IFF(first_paid_week IS NOT NULL, first_week.dim_installation_id, NULL) AS all_time_conversion_installation_id,
    IFF(all_time_conversion_installation_id IS NOT NULL AND is_landed_first_order IS NOT NULL, first_week.dim_installation_id, NULL) AS all_time_first_order_installation_id
FROM first_week
LEFT JOIN {{ ref('mart_ping_instance_metric') }} ping
    ON ping.dim_installation_id = first_week.dim_installation_id
    AND DATEDIFF('day',first_trial_week,ping_created_date_week) BETWEEN 0 AND 14
    AND ping.is_last_ping_of_week = TRUE
    AND ((ping.is_smau = TRUE AND ping.stage_name IN ('verify','plan')) OR (ping.metrics_path = 'usage_activity_by_stage_monthly.create.merge_requests'))
    AND ping.is_internal = FALSE
    AND ping.is_trial = TRUE
WHERE first_trial_week IS NOT NULL
AND first_trial_week < IFNULL(first_paid_week,CURRENT_DATE)
GROUP BY ALL

), activations_sm_free AS (

SELECT
    first_week.dim_installation_id,
    ping.dim_crm_account_id,
    first_ping_edition,
    first_week.sales_segment,
    DATE_TRUNC('month',first_free_week) AS reporting_month,
    first_free_week,
    first_trial_week,
    first_paid_week,
    MAX(umau_value) AS umau,
    COUNT(DISTINCT IFF(metric_value > 0, stage_name,NULL)) AS stages_adopted,
    IFF(
        IFNULL(umau,0) >= 3 OR IFNULL(stages_adopted >= 1,0),
        first_week.dim_installation_id,NULL) AS activated_installation_id,
    IFF(DATEDIFF('day',first_free_week,first_paid_week) BETWEEN 0 AND 75, first_week.dim_installation_id, NULL) AS day_75_conversion_installation_id,
    IFF(day_75_conversion_installation_id IS NOT NULL AND is_landed_first_order IS NOT NULL, first_week.dim_installation_id, NULL) AS day_75_first_order_installation_id,
    IFF(first_paid_week IS NOT NULL, first_week.dim_installation_id, NULL) AS all_time_conversion_installation_id,
    IFF(all_time_conversion_installation_id IS NOT NULL AND is_landed_first_order IS NOT NULL, first_week.dim_installation_id, NULL) AS all_time_first_order_installation_id
FROM first_week
JOIN {{ ref('mart_ping_instance_metric') }} ping
    ON ping.dim_installation_id = first_week.dim_installation_id
    AND DATEDIFF('day',first_free_week,ping_created_date_week) BETWEEN 0 AND 14
    AND ping.is_last_ping_of_week = TRUE
    AND ((ping.is_smau = TRUE AND ping.stage_name IN ('verify','plan')) OR (ping.metrics_path = 'usage_activity_by_stage_monthly.create.merge_requests'))
    AND ping.is_internal = FALSE
    AND ping.is_paid_subscription = FALSE
    AND ping.is_trial = FALSE
WHERE first_trial_week IS NULL
AND first_free_week IS NOT NULL

AND first_free_week < IFNULL(first_paid_week,CURRENT_DATE)
AND
    ping.dim_crm_account_id IS NOT NULL
GROUP BY ALL
QUALIFY ROW_NUMBER() OVER (PARTITION BY ping.dim_crm_account_id ORDER BY reporting_month DESC) =1

), opportunity_mapper AS (
SELECT
o.dim_crm_account_id,
p.sfdc_record_id,
subscription_start_date,
is_mid_market_plus,
CASE WHEN REPORT_ROLE_LEVEL_1 = 'SMB' THEN TRUE ELSE FALSE END AS smb_flag,
sales_qualified_source_name,
CASE WHEN SALES_QUALIFIED_SOURCE_NAME = 'Web Direct Generated' THEN TRUE ELSE FALSE END as web_direct_or_sales_assisted,
REPORT_ROLE_LEVEL_1,
o.is_new_logo_first_order,
o.new_logo_count,
o.created_date AS opportunity_created_date
FROM
{{ ref('mart_crm_opportunity') }} o
LEFT JOIN 
{{ ref('mart_crm_person') }} p ON p.dim_crm_account_id = o.dim_crm_account_id

),crm_account_mapper AS (
SELECT
*
FROM
opportunity_mapper
QUALIFY ROW_NUMBER() OVER (PARTITION BY dim_crm_account_id ORDER BY opportunity_created_date DESC) = 1
), sm_trials_prep AS (
SELECT
m.campaign_member_created_date,
p.dim_crm_account_id,
p.sfdc_record_id

FROM
{{ ref('sfdc_campaign_member') }} m 
LEFT JOIN 
{{ ref('mart_crm_person') }} p ON p.sfdc_record_id::VARCHAR = m.lead_or_contact_id::VARCHAR
WHERE
m.campaign_id = '70161000000VwZbAAK'
GROUP BY ALL

), dotcom_prep AS (
SELECT
o.ultimate_parent_namespace_id::VARCHAR AS identifier_to_aggregate,
m.dim_crm_account_id,
o.namespace_type,
o.first_trial_start_date,
o.namespace_created_date AS created_date,
is_mid_market_plus,
smb_flag,
sales_qualified_source_name,
web_direct_or_sales_assisted,
REPORT_ROLE_LEVEL_1,
new_logo_count,
o.namespace_contains_valuable_signup,
o.has_team_activation,
CASE WHEN o.first_trial_type IN (1, 5) THEN 'Trial' ELSE 'Free' END AS source_type,
'.com' AS delivery_type,
FROM
{{ ref('rpt_namespace_onboarding') }} o
LEFT JOIN opportunity_mapper m ON m.sfdc_record_id::VARCHAR = o.sfdc_record_id::VARCHAR
WHERE 
  IFNULL(is_deleted, FALSE) = FALSE --namespace not deleted
  AND (first_paid_subscription_start_date >= namespace_created_date --namespace converted on/after creation date
    OR first_paid_subscription_start_date IS NULL) --or namespace did not convert
  AND (first_trial_type IN (1, 5) --Ultimate trial from free namespace
    OR first_trial_type IS NULL) --or namespace did not trial
), not_dotcom AS (
SELECT
d.dim_installation_id::VARCHAR AS identifier_to_aggregate,
d.dim_crm_account_id,
NULL AS namespace_type,
d.first_trial_week AS first_trial_start_date,
d.first_free_week AS created_date,
--d.first_edition,
--d.is_landed_first_order,
--d.sales_segment,
--d.first_paid_week,
is_mid_market_plus,
smb_flag,
sales_qualified_source_name,
web_direct_or_sales_assisted,
REPORT_ROLE_LEVEL_1,
new_logo_count,
NULL AS namespace_contains_valuable_signup,
d.has_team_activation,
CASE WHEN first_trial_week IS NOT NULL THEN 'Trial' ELSE 'Free' END AS source_type,
d.ping_deployment_type
FROM
daves_sm d
LEFT JOIN 
crm_account_mapper m ON m.dim_crm_account_id = d.dim_crm_account_id
WHERE d.FIRST_PING_EDITION = 'EE'
), prep_unify AS (
SELECT
*
FROM
not_dotcom 
UNION ALL 
SELECT
*
FROM
dotcom_prep
), dedup AS (
SELECT
p.identifier_to_aggregate,
p.dim_crm_account_id,
p.namespace_type,
COALESCE(p.first_trial_start_date,p.created_date) AS date_day, -- intention of this is to have one column for reporting that will defaul to fo_month, trial then created as that seems to be consistent grain wanted.
p.first_trial_start_date,
p.created_date,
MAX(p.is_mid_market_plus) AS is_mid_market_plus,
MAX(p.smb_flag) AS smb_flag,
p.SALES_QUALIFIED_SOURCE_NAME,
MAX(p.WEB_DIRECT_OR_SALES_ASSISTED) AS web_direct_or_sales_assisted,
p.report_role_level_1,
MAX(p.new_logo_count) AS new_logo_count,
MAX(p.namespace_contains_valuable_signup) AS namepsace_contains_valuable_signup,
MAX(p.has_team_activation) AS has_team_activation,
MAX(CASE WHEN SOURCE_TYPE = 'Trial' THEN 1 ELSE 0 END) AS Trialed,
p.ping_deployment_type
FROM
prep_unify p 
GROUP BY ALL 
QUALIFY ROW_NUMBER() OVER (PARTITION BY IDENTIFIER_TO_AGGREGATE ORDER BY created_date DESC) = 1
),fo_mapper_prep AS (
SELECT
d.identifier_to_aggregate,
a.dim_crm_account_id,
a.arr_month,
MAX(a.is_landed_arr_first_order) AS is_landed_arr_first_order,
SUM(a.arr) AS arr
FROM
{{ ref('mart_arr') }} a 
LEFT JOIN 
dedup d ON d.dim_crm_account_id = a.dim_crm_account_id
WHERE
a.is_landed_arr_first_order = TRUE
AND
a.arr_month < CURRENT_DATE
GROUP BY ALL

),fo_mapper AS (
SELECT
d.identifier_to_aggregate,
d.dim_crm_account_id,
d.arr_month AS fo_arr_month,
d.is_landed_arr_first_order,
d.arr
FROM
fo_mapper_prep d
QUALIFY ROW_NUMBER() OVER (PARTITION BY d.dim_crm_account_id ORDER BY d.arr_month DESC) = 1

), data AS (
SELECT
--f.* EXCLUDE (identifier_to_aggregate,dim_crm_account_id),
d.* EXCLUDE trialed,
CASE WHEN d.trialed = 1 THEN 'Trial' ELSE 'Free' END AS source_type
FROM
dedup d
--JOIN {{ ref('dim_date') }} dd ON dd.date_day = d.created_date
--LEFT JOIN fo_mapper f ON f.identifier_to_aggregate = d.identifier_to_aggregate
WHERE
DATE_TRUNC(MONTH,d.date_day) > DATEADD(MONTH,-36,CURRENT_DATE)

)

SELECT
*
FROM
data d
