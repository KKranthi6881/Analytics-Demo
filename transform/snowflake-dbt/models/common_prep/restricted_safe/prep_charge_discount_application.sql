{{ simple_cte([
    ('prep_charge_base', 'prep_charge_base'),
]) }},

mrr_replacement_non_discount_charges AS (
  SELECT
    subscription_name,
    subscription_name_slugify,
    subscription_version,
    subscription_created_by_id,
    rate_plan_charge_number,
    rate_plan_charge_version,
    rate_plan_charge_segment,
    dim_charge_id,
    dim_product_detail_id,
    dim_amendment_id_charge,
    dim_subscription_id,
    dim_billing_account_id,
    dim_crm_account_id,
    dim_parent_crm_account_id,
    dim_order_id,
    effective_start_date_id,
    effective_end_date_id,
    subscription_status,
    rate_plan_name,
    rate_plan_charge_name,
    rate_plan_charge_description,
    is_last_segment,
    discount_level,
    charge_type,
    rate_plan_charge_amendement_type,
    unit_of_measure,
    is_paid_in_full,
    months_of_future_billings,
    is_included_in_arr_calc,
    subscription_start_date,
    subscription_end_date,
    effective_start_date,
    effective_end_date,
    effective_start_month,
    effective_end_month,
    charged_through_date,
    charge_created_date,
    charge_updated_date,
    charge_term,
    billing_period,
    specific_billing_period,
    net_mrr AS mrr,
    delta_mrc,
    list_price,
    extended_list_price,
    quantity,
    previous_quantity_calc,
    previous_quantity,
    delta_quantity_calc,
    delta_quantity,
    net_tcv AS tcv,
    delta_tcv,
    is_manual_charge,
    otc_discountpercentage__c,
    is_discount_charge,
    discount_charge_type
  FROM charges_with_discount_identification
  WHERE is_discount_charge = FALSE

),

mrr_calculations AS (
  SELECT
    subscription_name,
    subscription_name_slugify,
    subscription_version,
    subscription_created_by_id,
    rate_plan_charge_number,
    rate_plan_charge_version,
    rate_plan_charge_segment,
    dim_charge_id,
    dim_product_detail_id,
    dim_amendment_id_charge,
    dim_subscription_id,
    dim_billing_account_id,
    dim_crm_account_id,
    dim_parent_crm_account_id,
    dim_order_id,
    effective_start_date_id,
    effective_end_date_id,
    subscription_status,
    rate_plan_name,
    rate_plan_charge_name,
    rate_plan_charge_description,
    is_last_segment,
    discount_level,
    charge_type,
    rate_plan_charge_amendement_type,
    unit_of_measure,
    is_paid_in_full,
    months_of_future_billings,
    is_included_in_arr_calc,
    subscription_start_date,
    subscription_end_date,
    effective_start_date,
    effective_end_date,
    effective_start_month,
    effective_end_month,
    charged_through_date,
    charge_created_date,
    charge_updated_date,
    charge_term,
    billing_period,
    specific_billing_period,
    mrr,
    LAG(mrr, 1) OVER (
      PARTITION BY subscription_name, rate_plan_charge_number
      ORDER BY rate_plan_charge_segment, subscription_version
    )                               AS previous_mrr_calc,
    COALESCE (previous_mrr_calc, 0) AS previous_mrr,
    mrr - previous_mrr              AS delta_mrr_calc,
    CASE
      WHEN LOWER(subscription_status) = 'active' AND subscription_end_date <= CURRENT_DATE AND is_last_segment = TRUE
        THEN -previous_mrr
      WHEN LOWER(subscription_status) = 'cancelled' AND is_last_segment = TRUE
        THEN -previous_mrr
      ELSE delta_mrr_calc
    END                             AS delta_mrr,
    delta_mrc,
    mrr * 12                        AS arr,
    previous_mrr * 12               AS previous_arr,
    delta_mrc * 12                  AS delta_arc,
    delta_mrr * 12                  AS delta_arr,
    list_price,
    extended_list_price,
    quantity,
    previous_quantity_calc,
    previous_quantity,
    delta_quantity_calc,
    delta_quantity,
    tcv,
    delta_tcv,
    CASE
      WHEN is_paid_in_full = FALSE THEN months_of_future_billings * mrr
      ELSE 0
    END                             AS estimated_total_future_billings,
    is_manual_charge
  FROM mrr_replacement_non_discount_charges

),

add_type_of_arr_change AS (

  SELECT
    *,
    CASE
      WHEN subscription_version = 1
        THEN 'New'
      WHEN LOWER(subscription_status) = 'active' AND subscription_end_date <= CURRENT_DATE
        THEN 'Churn'
      WHEN LOWER(subscription_status) = 'cancelled'
        THEN 'Churn'
      WHEN arr < previous_arr AND arr > 0
        THEN 'Contraction'
      WHEN arr > previous_arr AND subscription_version > 1
        THEN 'Expansion'
      WHEN arr = previous_arr
        THEN 'No Impact'
    END AS type_of_arr_change
  FROM mrr_calculations
)

SELECT *
FROM add_type_of_arr_change
