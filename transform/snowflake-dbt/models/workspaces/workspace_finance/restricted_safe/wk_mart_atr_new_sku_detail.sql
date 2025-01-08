{{ config(
    materialized="table",
) }}

{{ simple_cte([
    ('dim_subscription', 'dim_subscription'),
    ('mart_crm_opportunity', 'mart_crm_opportunity'),
    ('FCT_AVAILABLE_TO_RENEW_SNAPSHOT_MODEL', 'FCT_AVAILABLE_TO_RENEW_SNAPSHOT_MODEL'),
    ('dim_product_detail', 'dim_product_detail')

]) }}


-- Day 5 ATR Detail (New SKU) with new MYB/ATR model refined for legacy ramps only (no contract resets or change of entity)

-- PART 1 of the new mart - identifying the legacy ramps and marking MYB for Y1 and 2 and ATR for Y3

WITH all_cancelled AS (

-- all cancelled subscriptions - this includes the change of entity and contract resets
-- should not be sub_1

SELECT DISTINCT
SUBSCRIPTION_NAME
FROM DIM_SUBSCRIPTION
WHERE SUBSCRIPTION_STATUS = 'Cancelled'

),

cdot_created_subscriptions AS (

-- subscriptions created via CDot
-- should not be sub_2

SELECT
SUBSCRIPTION_NAME
FROM DIM_SUBSCRIPTION
WHERE (CREATED_BY_ID = '2c92a0107bde3653017bf00cd8a86d5a'
OR CREATED_BY_ID = '2c92a0fd55822b4d015593ac264767f2'
OR CREATED_BY_ID = '2c92a0fd567e2cff01568f5d58ec336f')
AND subscription_version = 1

),


sub_version AS (

-- marking the last version with row number

SELECT
dim_subscription.dim_subscription_id,
dim_subscription.dim_crm_opportunity_id,
dim_subscription.subscription_name,
dim_subscription.subscription_start_date,
dim_subscription.subscription_end_date,
dim_subscription.dim_crm_account_id,
dim_subscription.subscription_version,
dim_subscription.zuora_renewal_subscription_name,
dim_subscription.CREATED_BY_ID,
ROW_NUMBER() OVER (PARTITION BY dim_subscription.subscription_name ORDER BY dim_subscription.subscription_version DESC) AS row_num
FROM dim_subscription

),

last_sub_version AS (

-- picking the last version by the row number

SELECT *
FROM sub_version
WHERE row_num = 1

),

cancelled_per_start_date AS (

-- in last versions determine subscriptions cancelled per start date

SELECT last_sub_version.*
FROM last_sub_version
WHERE last_sub_version.subscription_start_date = last_sub_version.subscription_end_date

),

first_version_non_cancelled AS (

-- joining to remove subscriptions cancelled per start date and filtering version 1 only for renewal subscriptions

SELECT
sub_version.dim_subscription_id,
sub_version.dim_crm_opportunity_id,
sub_version.subscription_name,
sub_version.subscription_start_date,
sub_version.subscription_end_date,
sub_version.dim_crm_account_id,
sub_version.subscription_version,
sub_version.row_num
FROM sub_version
LEFT JOIN cancelled_per_start_date
ON sub_version.subscription_name = cancelled_per_start_date.subscription_name
WHERE cancelled_per_start_date.subscription_name IS NULL
AND sub_version.subscription_version = 1

),

last_version_non_cancelled AS (

-- joining to remove cancelled subscriptions for last version for prior subscriptions in lineage

SELECT
sub_version.dim_subscription_id,
sub_version.dim_crm_opportunity_id,
sub_version.subscription_name,
sub_version.subscription_start_date,
sub_version.subscription_end_date,
sub_version.dim_crm_account_id,
sub_version.subscription_version,
sub_version.zuora_renewal_subscription_name,
sub_version.row_num
FROM sub_version
LEFT JOIN cancelled_per_start_date
ON sub_version.subscription_name = cancelled_per_start_date.subscription_name
LEFT JOIN mart_crm_opportunity
ON sub_version.dim_crm_opportunity_id = mart_crm_opportunity.dim_crm_opportunity_id
WHERE cancelled_per_start_date.subscription_name IS NULL
AND sub_version.row_num = 1
AND mart_crm_opportunity.record_type_name = 'Standard'

),

sub_1 AS (

-- identifying subscription 1 in line

SELECT
DIM_SUBSCRIPTION.SUBSCRIPTION_NAME,
TRIM(DIM_SUBSCRIPTION.ZUORA_RENEWAL_SUBSCRIPTION_NAME) AS ZUORA_RENEWAL_SUBSCRIPTION_NAME,
DIM_SUBSCRIPTION.SUBSCRIPTION_END_DATE,
DIM_SUBSCRIPTION.DIM_CRM_OPPORTUNITY_ID,
DIM_SUBSCRIPTION.SUBSCRIPTION_CREATED_DATE,
DIM_SUBSCRIPTION.DIM_BILLING_ACCOUNT_ID AS subscription_billing_account,
DIM_BILLING_ACCOUNT_ID_INVOICE_OWNER_ACCOUNT AS invoice_owner
FROM DIM_SUBSCRIPTION
LEFT JOIN all_cancelled
ON dim_subscription.SUBSCRIPTION_NAME = all_cancelled.subscription_name
WHERE DIM_SUBSCRIPTION.ZUORA_RENEWAL_SUBSCRIPTION_NAME != ''
AND all_cancelled.subscription_name IS NULL

),

sub_2 AS (

-- identifying subscription 2 in line

SELECT DISTINCT
DIM_SUBSCRIPTION.SUBSCRIPTION_NAME,
DIM_SUBSCRIPTION.SUBSCRIPTION_START_DATE,
DIM_subscription.SUBSCRIPTION_END_DATE,
DIM_SUBSCRIPTION.SUBSCRIPTION_CREATED_DATE,
DIM_SUBSCRIPTION.DIM_BILLING_ACCOUNT_ID AS renewal_subscription_billing_account,
dim_subscription.CREATED_BY_ID,
DIM_BILLING_ACCOUNT_ID_INVOICE_OWNER_ACCOUNT AS renewal_invoice_owner
FROM DIM_SUBSCRIPTION
LEFT JOIN first_version_non_cancelled
ON DIM_SUBSCRIPTION.SUBSCRIPTION_NAME = first_version_non_cancelled.subscription_name
LEFT JOIN cdot_created_subscriptions
ON DIM_SUBSCRIPTION.SUBSCRIPTION_NAME = cdot_created_subscriptions.subscription_name
WHERE first_version_non_cancelled.subscription_name IS NOT NULL
AND cdot_created_subscriptions.subscription_name IS NULL

),

all_ramps_with_multiple_subs AS (

-- connecting subscription 1 and 2 by end and start date and billing account

SELECT DISTINCT
sub_1.SUBSCRIPTION_NAME,
opp_1.OPPORTUNITY_NAME,
opp_1.OPPORTUNITY_CATEGORY,
sub_1.SUBSCRIPTION_CREATED_DATE,
sub_1.ZUORA_RENEWAL_SUBSCRIPTION_NAME,
sub_1.SUBSCRIPTION_END_DATE,
sub_1.subscription_billing_account,
opp_2.OPPORTUNITY_NAME AS renewal_opportunity_name,
opp_2.OPPORTUNITY_CATEGORY AS renewal_opportunity_category,
sub_2.SUBSCRIPTION_NAME AS sub_2_subscription_name,
sub_2.SUBSCRIPTION_START_DATE,
sub_2.SUBSCRIPTION_END_DATE AS renewal_subscription_end_date,
sub_2.SUBSCRIPTION_CREATED_DATE AS RENEWAL_SUBSCRIPTION_CREATED_DATE,
sub_2.renewal_subscription_billing_account
FROM sub_1
INNER JOIN sub_2
ON sub_1.ZUORA_RENEWAL_SUBSCRIPTION_NAME = sub_2.SUBSCRIPTION_NAME
LEFT JOIN MART_CRM_OPPORTUNITY opp_1
ON sub_1.DIM_CRM_OPPORTUNITY_ID = opp_1.DIM_CRM_OPPORTUNITY_ID
LEFT JOIN DIM_SUBSCRIPTION
ON DIM_SUBSCRIPTION.SUBSCRIPTION_NAME = sub_1.ZUORA_RENEWAL_SUBSCRIPTION_NAME
LEFT JOIN MART_CRM_OPPORTUNITY opp_2
ON DIM_SUBSCRIPTION.DIM_CRM_OPPORTUNITY_ID = opp_2.DIM_CRM_OPPORTUNITY_ID
WHERE sub_1.SUBSCRIPTION_END_DATE = sub_2.SUBSCRIPTION_START_DATE
AND sub_1.subscription_billing_account = sub_2.renewal_subscription_billing_account
AND sub_1.invoice_owner = sub_2.renewal_invoice_owner

),

unioned AS (

-- union to get a list of all legacy ramp subscription names

SELECT DISTINCT 
SUBSCRIPTION_NAME,
subscription_billing_account,
SUBSCRIPTION_END_DATE
FROM all_ramps_with_multiple_subs

UNION

SELECT DISTINCT 
sub_2_subscription_name AS SUBSCRIPTION_NAME,
renewal_subscription_billing_account AS subscription_billing_account,
renewal_subscription_end_date AS SUBSCRIPTION_END_DATE
FROM all_ramps_with_multiple_subs

),

renewal_filled_in AS (

-- identify last ramp in the lineage

SELECT
DIM_SUBSCRIPTION_ID,
SUBSCRIPTION_NAME,
ZUORA_RENEWAL_SUBSCRIPTION_NAME
FROM PROD.COMMON.DIM_SUBSCRIPTION
WHERE ZUORA_RENEWAL_SUBSCRIPTION_NAME != ''

),

is_available_to_renew AS (

-- mark the ramps MYB vs. ATR

SELECT DISTINCT
unioned.SUBSCRIPTION_NAME,
renewal_filled_in.SUBSCRIPTION_NAME AS column2,
CASE 
WHEN column2 IS NULL THEN 'ATR'
ELSE 'MYB'
END AS is_available_to_renew
FROM unioned
LEFT JOIN renewal_filled_in
ON renewal_filled_in.SUBSCRIPTION_NAME = unioned.SUBSCRIPTION_NAME

),

-- PART 2 - the actual 'Day 5 ATR Detail (New SKU)'

rpt_available_to_renew_combined AS (

WITH snapshot_dates AS (
    
    SELECT DISTINCT
      first_day_of_month,
      CASE WHEN first_day_of_month < '2024-03-01'
        THEN snapshot_date_fpa
      ELSE snapshot_date_fpa_fifth 
      END                                   AS snapshot_date_fpa
    FROM "PROD".common.dim_date

), fct_available_to_renew_snapshot AS (

    SELECT *
    FROM FCT_AVAILABLE_TO_RENEW_SNAPSHOT_MODEL

), prep AS (

    SELECT 
      fct_available_to_renew_snapshot.*,
      snapshot_dates.first_day_of_month,
      dim_product_detail.product_tier_name,
      dim_product_detail.product_delivery_type
    FROM fct_available_to_renew_snapshot
    INNER JOIN snapshot_dates
      ON fct_available_to_renew_snapshot.snapshot_date = snapshot_dates.snapshot_date_fpa
    LEFT JOIN dim_product_detail
    ON fct_available_to_renew_snapshot.dim_product_detail_id = dim_product_detail.dim_product_detail_id

), final AS (

SELECT
snapshot_date,
fiscal_year AS renewal_fiscal_year,
renewal_month,
fiscal_quarter_name_fy,
(CASE WHEN b.PRODUCT_RATE_PLAN_NAME ilike '%12x5%' THEN '12x5'
WHEN b.PRODUCT_RATE_PLAN_NAME ilike '%24x7%' THEN '24x7'
WHEN b.PRODUCT_RATE_PLAN_CATEGORY ilike '%Duo%' THEN 'Duo'
WHEN b.PRODUCT_RATE_PLAN_CATEGORY ilike '%Enterprise Agile Planning%' THEN 'Enterprise Agile Planning'
WHEN b.PRODUCT_RATE_PLAN_CATEGORY ilike '%Dedicated%' THEN 'Dedicated - Ultimate'
WHEN a.PRODUCT_TIER_NAME ilike '%Premium%' then 'Premium'
WHEN a.PRODUCT_TIER_NAME ilike '%Ultimate%' then 'Ultimate'
WHEN a.PRODUCT_TIER_NAME ilike '%Bronze%' or a.PRODUCT_TIER_NAME ilike '%Starter%' THEN 'Bronze/Starter'
ELSE a.PRODUCT_TIER_NAME END ) as product_name,
a.PRODUCT_TIER_NAME,
a.product_delivery_type,
CASE 
WHEN is_available_to_renew.is_available_to_renew IS NULL THEN 'ATR'
ELSE is_available_to_renew.is_available_to_renew
END AS bookings_type,
SUM(arr) AS arr
from rpt_available_to_renew_combined a
left join prod.common.dim_product_detail b
on a.DIM_PRODUCT_DETAIL_ID=b.DIM_PRODUCT_DETAIL_ID
LEFT JOIN is_available_to_renew
ON is_available_to_renew.subscription_name = a.subscription_name
GROUP BY 1,2,3,4,5,6,7,8
ORDER BY 1 DESC, 2 DESC,3,4,5

)

)

{{ dbt_audit(
cte_ref="final",
created_by="@apiaseczna",
updated_by="@apiaseczna",
created_date="2025-01-07",
updated_date="2025-01-07"
) }}

