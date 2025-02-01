/* {{ config({
        "materialized": "table",
        "transient": false,
        "alias": "mart_arr_all"
    })
}} */

{{ mart_arr_with_zero_dollar_charges_fields('fct_mrr_with_zero_dollar_charges') }}
, cohort_diffs AS (

  SELECT
    joined.*,
    joined.date_actual AS arr_month
    datediff(month, billing_account_cohort_month, arr_month)     AS months_since_billing_account_cohort_start,
    datediff(quarter, billing_account_cohort_quarter, arr_month) AS quarters_since_billing_account_cohort_start,
    datediff(month, crm_account_cohort_month, arr_month)         AS months_since_crm_account_cohort_start,
    datediff(quarter, crm_account_cohort_quarter, arr_month)     AS quarters_since_crm_account_cohort_start,
    datediff(month, parent_account_cohort_month, arr_month)      AS months_since_parent_account_cohort_start,
    datediff(quarter, parent_account_cohort_quarter, arr_month)  AS quarters_since_parent_account_cohort_start,
    datediff(month, subscription_cohort_month, arr_month)        AS months_since_subscription_cohort_start,
    datediff(quarter, subscription_cohort_quarter, arr_month)    AS quarters_since_subscription_cohort_start
  FROM joined

), parent_arr AS (

    SELECT
      arr_month,
      dim_parent_crm_account_id,
      SUM(arr)                                   AS arr
    FROM joined
    {{ dbt_utils.group_by(n=2) }}

), parent_arr_band_calc AS (

    SELECT
      arr_month,
      dim_parent_crm_account_id,
      CASE
        WHEN arr > 5000 THEN 'ARR > $5K'
        WHEN arr <= 5000 THEN 'ARR <= $5K'
      END                                        AS arr_band_calc
    FROM parent_arr

), final_table AS (

    SELECT
      --primary_key
      cohort_diffs.primary_key,

      --Foreign Keys
      cohort_diffs.arr_month,
      cohort_diffs.dim_billing_account_id,
      cohort_diffs.dim_crm_account_id,
      cohort_diffs.dim_subscription_id,
      cohort_diffs.dim_product_detail_id,
      cohort_diffs.dim_charge_id,

      --date info
      cohort_diffs.fiscal_quarter_name_fy,
      cohort_diffs.fiscal_year,
      cohort_diffs.subscription_start_month,
      cohort_diffs.subscription_end_month,

      --billing account info
      cohort_diffs.sold_to_country,
      cohort_diffs.billing_account_name,
      cohort_diffs.billing_account_number,
      cohort_diffs.ssp_channel,
      cohort_diffs.po_required,
      cohort_diffs.auto_pay,
      cohort_diffs.default_payment_method_type,

      -- crm account info
      cohort_diffs.crm_account_name,
      cohort_diffs.dim_parent_crm_account_id,
      cohort_diffs.parent_crm_account_name,
      cohort_diffs.parent_crm_account_sales_segment,
      cohort_diffs.parent_crm_account_industry,
      cohort_diffs.crm_account_employee_count_band,
      cohort_diffs.health_score_color,
      cohort_diffs.health_number,
      cohort_diffs.is_jihu_account,
      cohort_diffs.parent_crm_account_lam,
      cohort_diffs.parent_crm_account_lam_dev_count,
      cohort_diffs.parent_crm_account_business_unit,
      cohort_diffs.parent_crm_account_geo,
      cohort_diffs.parent_crm_account_region,
      cohort_diffs.parent_crm_account_area,
      cohort_diffs.parent_crm_account_role_type,
      cohort_diffs.parent_crm_account_territory,
      cohort_diffs.parent_crm_account_max_family_employee,
      cohort_diffs.parent_crm_account_upa_country,
      cohort_diffs.parent_crm_account_upa_state,
      cohort_diffs.parent_crm_account_upa_city,
      cohort_diffs.parent_crm_account_upa_street,
      cohort_diffs.parent_crm_account_upa_postal_code,
      cohort_diffs.crm_account_employee_count,

      --subscription info
      cohort_diffs.dim_subscription_id_original,
      cohort_diffs.subscription_status,
      cohort_diffs.subscription_sales_type,
      cohort_diffs.subscription_name,
      cohort_diffs.subscription_name_slugify,
      cohort_diffs.oldest_subscription_in_cohort,
      cohort_diffs.subscription_lineage,
      cohort_diffs.subscription_cohort_month,
      cohort_diffs.subscription_cohort_quarter,
      cohort_diffs.billing_account_cohort_month,
      cohort_diffs.billing_account_cohort_quarter,
      cohort_diffs.crm_account_cohort_month,
      cohort_diffs.crm_account_cohort_quarter,
      cohort_diffs.parent_account_cohort_month,
      cohort_diffs.parent_account_cohort_quarter,
      cohort_diffs.auto_renew_native_hist,
      cohort_diffs.auto_renew_customerdot_hist,
      cohort_diffs.turn_on_cloud_licensing,
      cohort_diffs.turn_on_operational_metrics,
      cohort_diffs.contract_operational_metrics,
      cohort_diffs.contract_auto_renewal,
      cohort_diffs.turn_on_auto_renewal,
      cohort_diffs.contract_seat_reconciliation,
      cohort_diffs.turn_on_seat_reconciliation,
      cohort_diffs.invoice_owner_account,
      cohort_diffs.creator_account,
      cohort_diffs.was_purchased_through_reseller,

      --product info
      cohort_diffs.product_tier_name,
      cohort_diffs.product_delivery_type,
      cohort_diffs.product_deployment_type,
      cohort_diffs.product_category,
      cohort_diffs.product_rate_plan_category,
      cohort_diffs.product_ranking,
      cohort_diffs.service_type,
      cohort_diffs.product_rate_plan_charge_name,
      cohort_diffs.product_rate_plan_name,
      cohort_diffs.is_licensed_user,
      cohort_diffs.is_licensed_user_base_product,
      cohort_diffs.is_arpu,
    
      -- MRR values
      cohort_diffs.unit_of_measure,
      cohort_diffs.mrr,
      cohort_diffs.arr,
      cohort_diffs.quantity,
      cohort_diffs.months_since_billing_account_cohort_start,
      cohort_diffs.quarters_since_billing_account_cohort_start,
      cohort_diffs.months_since_crm_account_cohort_start,
      cohort_diffs.quarters_since_crm_account_cohort_start,
      cohort_diffs.months_since_parent_account_cohort_start,
      cohort_diffs.quarters_since_parent_account_cohort_start,
      cohort_diffs.months_since_subscription_cohort_start,
      cohort_diffs.quarters_since_subscription_cohort_start,
      parent_arr_band_calc.arr_band_calc

    FROM cohort_diffs
    LEFT JOIN parent_arr_band_calc
      ON cohort_diffs.arr_month = parent_arr_band_calc.arr_month
      AND cohort_diffs.dim_parent_crm_account_id = parent_arr_band_calc.dim_parent_crm_account_id

)

{{ dbt_audit(
    cte_ref="final_table",
    created_by="@snalamaru",
    updated_by="@rakhireddy",
    created_date="2023-12-01",
    updated_date="2025-01-31"
) }}
