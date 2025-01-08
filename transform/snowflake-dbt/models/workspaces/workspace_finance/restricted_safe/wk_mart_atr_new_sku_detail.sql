{{ config(
    materialized="table",
    tags=["mnpi"]
) }}

{{ simple_cte([
    ('dim_subscription', 'dim_subscription'),
    ('mart_crm_opportunity', 'mart_crm_opportunity'),
    ('fct_available_to_renew_snapshot_model', 'fct_available_to_renew_snapshot_model'),
    ('dim_product_detail', 'dim_product_detail'),
    ('dim_date', 'dim_date')

]) }}


-- Day 5 ATR Detail (New SKU) with new MYB/ATR model refined for legacy ramps only (no contract resets or change of entity)

-- PART 1 of the new mart - identifying the legacy ramps AND marking MYB for Y1 AND 2 AND ATR for Y3

WITH all_cancelled AS (

-- all cancelled subscriptions - this includes the change of entity AND contract resets
-- should not be sub_1

SELECT DISTINCT
subscription_name
FROM dim_subscription
WHERE subscription_status = 'Cancelled'

),

cdot_created_subscriptions AS (

-- subscriptions created via CDot
-- should not be sub_2

SELECT
subscription_name
FROM dim_subscription
WHERE (created_by_id = '2c92a0107bde3653017bf00cd8a86d5a'
OR created_by_id = '2c92a0fd55822b4d015593ac264767f2'
OR created_by_id = '2c92a0fd567e2cff01568f5d58ec336f')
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

-- joining to remove subscriptions cancelled per start date AND filtering version 1 only for renewal subscriptions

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
AND mart_crm_opportunity.record_type_name = 'StANDard'

),

sub_1 AS (

-- identifying subscription 1 in line

SELECT
dim_subscription.subscription_name,
trim(dim_subscription.zuora_renewal_subscription_name) AS zuora_renewal_subscription_name,
dim_subscription.subscription_end_date,
dim_subscription.dim_crm_opportunity_id,
dim_subscription.subscription_created_date,
dim_subscription.dim_billing_account_id AS subscription_billing_account,
dim_billing_account_id_invoice_owner_account AS invoice_owner
FROM dim_subscription
LEFT JOIN all_cancelled
ON dim_subscription.subscription_name = all_cancelled.subscription_name
WHERE dim_subscription.zuora_renewal_subscription_name != ''
AND all_cancelled.subscription_name IS NULL

),

sub_2 AS (

-- identifying subscription 2 in line

SELECT DISTINCT
dim_subscription.subscription_name,
dim_subscription.subscription_start_date,
dim_subscription.subscription_end_date,
dim_subscription.subscription_created_date,
dim_subscription.dim_billing_account_id AS renewal_subscription_billing_account,
dim_subscription.created_by_id,
dim_billing_account_id_invoice_owner_account AS renewal_invoice_owner
FROM dim_subscription
LEFT JOIN first_version_non_cancelled
on dim_subscription.subscription_name = first_version_non_cancelled.subscription_name
LEFT JOIN cdot_created_subscriptions
ON dim_subscription.subscription_name = cdot_created_subscriptions.subscription_name
WHERE first_version_non_cancelled.subscription_name IS NOT NULL
AND cdot_created_subscriptions.subscription_name IS NULL

),

all_ramps_with_multiple_subs AS (

-- connecting subscription 1 AND 2 by end AND start date AND billing account

SELECT DISTINCT
sub_1.subscription_name,
opp_1.opportunity_name,
opp_1.opportunity_category,
sub_1.subscription_created_date,
sub_1.zuora_renewal_subscription_name,
sub_1.subscription_end_date,
sub_1.subscription_billing_account,
opp_2.opportunity_name AS renewal_opportunity_name,
opp_2.opportunity_category AS renewal_opportunity_category,
sub_2.subscription_name AS sub_2_subscription_name,
sub_2.subscription_start_date,
sub_2.subscription_end_date AS renewal_subscription_end_date,
sub_2.subscription_created_date AS renewal_subscription_created_date,
sub_2.renewal_subscription_billing_account
FROM sub_1
INNER JOIN sub_2
ON sub_1.zuora_renewal_subscription_name = sub_2.subscription_name
LEFT JOIN mart_crm_opportunity opp_1
ON sub_1.dim_crm_opportunity_id = opp_1.dim_crm_opportunity_id
LEFT JOIN dim_subscription
ON dim_subscription.subscription_name = sub_1.zuora_renewal_subscription_name
LEFT JOIN mart_crm_opportunity opp_2
ON dim_subscription.dim_crm_opportunity_id = opp_2.dim_crm_opportunity_id
WHERE sub_1.subscription_end_date = sub_2.subscription_start_date
AND sub_1.subscription_billing_account = sub_2.renewal_subscription_billing_account
AND sub_1.invoice_owner = sub_2.renewal_invoice_owner

),

unioned AS (

-- union to get a list of all legacy ramp subscription names

SELECT DISTINCT 
subscription_name,
subscription_billing_account,
subscription_end_date
FROM all_ramps_with_multiple_subs

UNION

SELECT DISTINCT 
sub_2_subscription_name AS subscription_name,
renewal_subscription_billing_account AS subscription_billing_account,
renewal_subscription_end_date AS subscription_end_date
FROM all_ramps_with_multiple_subs

),

renewal_filled_in AS (

-- identify last ramp in the lineage

SELECT
dim_subscription_id,
subscription_name,
zuora_renewal_subscription_name
FROM prod.common.dim_subscription
WHERE zuora_renewal_subscription_name != ''

),

is_available_to_renew AS (

-- mark the ramps MYB vs. ATR

SELECT DISTINCT
unioned.subscription_name,
renewal_filled_in.subscription_name AS temporary_renewal_subscription,
CASE 
WHEN temporary_renewal_subscription IS NULL THEN 'ATR'
ELSE 'MYB'
END AS is_available_to_renew
FROM unioned
LEFT JOIN renewal_filled_in
ON renewal_filled_in.subscription_name = unioned.subscription_name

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
    FROM dim_date

), fct_available_to_renew_snapshot AS (

    SELECT *
    FROM fct_available_to_renew_snapshot_model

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
(CASE WHEN dim_product_detail.product_rate_plan_name ilike '%12x5%' THEN '12x5'
WHEN dim_product_detail.product_rate_plan_name ilike '%24x7%' THEN '24x7'
WHEN dim_product_detail.product_rate_plan_category ilike '%duo%' THEN 'duo'
WHEN dim_product_detail.product_rate_plan_category ilike '%enterprise agile planning%' THEN 'enterprise agile planning'
WHEN dim_product_detail.product_rate_plan_category ilike '%dedicated%' THEN 'dedicated - ultimate'
WHEN rpt_available_to_renew_combined.product_tier_name ilike '%premium%' THEN 'premium'
WHEN rpt_available_to_renew_combined.product_tier_name ilike '%ultimate%' THEN 'ultimate'
WHEN rpt_available_to_renew_combined.product_tier_name ilike '%bronze%' or a.product_tier_name ilike '%starter%' THEN 'bronze/starter'
ELSE rpt_available_to_renew_combined.product_tier_name end ) AS product_name,
rpt_available_to_renew_combined.product_tier_name,
rpt_available_to_renew_combined.product_delivery_type,
CASE 
WHEN is_available_to_renew.is_available_to_renew IS NULL THEN 'ATR'
ELSE is_available_to_renew.is_available_to_renew
END AS bookings_type,
SUM(arr) AS arr
FROM rpt_available_to_renew_combined
LEFT JOIN dim_product_detail
ON rpt_available_to_renew_combined.dim_product_detail_id = dim_product_detail.dim_product_detail_id
LEFT JOIN is_available_to_renew
ON is_available_to_renew.subscription_name = rpt_available_to_renew_combined.subscription_name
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

