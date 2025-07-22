{{ simple_cte([
    ('prep_charge_base', 'prep_charge_base'),
    ('zuora_query_api_order_delta_mrr_source', 'order_delta_mrr'),
    ('zuora_query_api_charge_metrics_source', 'charge_metrics')
]) }},

charge_net_amounts_prep AS (

    SELECT
        charges_with_discount_identification.dim_charge_id,
        charges_with_discount_identification.rate_plan_charge_number,
        charges_with_discount_identification.rate_plan_charge_segment,
        
        MAX(CASE WHEN charge_metrics.mrr_net_amount IS NOT NULL
            THEN charge_metrics.mrr_net_amount END) AS charge_metrics_net_mrr,
            
        MAX(CASE WHEN charge_metrics.tcv_net_amount IS NOT NULL
            THEN charge_metrics.tcv_net_amount END) AS charge_metrics_net_tcv,
            
        MAX(CASE WHEN order_delta_mrr.mrr_net_amount IS NOT NULL
            THEN order_delta_mrr.mrr_net_amount END) AS order_delta_mrr_net_amount
        
    FROM charges_with_discount_identification
    LEFT JOIN charge_metrics
        ON charges_with_discount_identification.dim_charge_id = charge_metrics.rate_plan_charge_id
    LEFT JOIN order_delta_mrr
        ON charges_with_discount_identification.dim_charge_id = order_delta_mrr.rate_plan_charge_id
    GROUP BY charges_with_discount_identification.dim_charge_id, charges_with_discount_identification.rate_plan_charge_number, charges_with_discount_identification.rate_plan_charge_segment

), mrr_order_delta_and_charge_metrics AS (

  SELECT
   charges_with_discount_identification.*,
    -- ADD: Net amount calculations using the hierarchy logic (orderdeltamrr -> chargemetrics -> mrr)
        ABS(COALESCE(
            charge_net_amounts_prep.order_delta_mrr_net_amount,
            charge_net_amounts_prep.charge_metrics_net_mrr,
            charges_with_discount_identification.mrr  -- fallback to original mrr
        )) AS net_mrr,
        
        ABS(COALESCE(
            charge_net_amounts_prep.charge_metrics_net_tcv,
            charges_with_discount_identification.tcv  -- fallback to original tcv
        )) AS net_tcv
  FROM charges_with_discount_identification
  LEFT JOIN charge_net_amounts_prep
        ON charges_with_discount_identification.dim_charge_id = charge_net_amounts_prep.dim_charge_id

), mrr_replacement AS (

SELECT *,
    -- Replace mrr with net_mrr only when mrr > net_mrr (indicating a discount exists)
    CASE 
      WHEN mrr > net_mrr THEN net_mrr
      ELSE mrr
    END AS final_mrr,
    
    -- Replace tcv with net_tcv only when mrr > net_mrr (indicating a discount exists)
    CASE 
      WHEN mrr > net_mrr THEN net_tcv
      ELSE tcv
    END AS final_tcv
FROM mrr_order_delta_and_charge_metrics

), mrr_calculations AS (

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
charge_type,
rate_plan_charge_amendment_type,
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
final_mrr AS mrr,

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
    final_tcv AS tcv,
    delta_tcv,
    CASE
      WHEN is_paid_in_full = FALSE THEN months_of_future_billings * mrr
      ELSE 0
    END                             AS estimated_total_future_billings,
    is_manual_charge
  FROM mrr_replacement
  WHERE is_discount_charge = FALSE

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
