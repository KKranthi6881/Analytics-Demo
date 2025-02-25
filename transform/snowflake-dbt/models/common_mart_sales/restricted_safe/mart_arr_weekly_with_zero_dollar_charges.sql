{{ config({
        "materialized": "table",
        "transient": false,
        "alias": "mart_arr_all_weekly"
    })
}}

{{ mart_arr_source('fct_mrr_weekly_with_zero_dollar_charges') }},

joined_with_extra_fields AS (
  SELECT
    joined.date_actual                                                         AS arr_week,
    {{ mart_arr_with_zero_dollar_charges_fields('joined') }}
    joined.parent_crm_account_sales_segment_legacy
    FROM joined
),

 final AS (

    SELECT
      --primary_key
      primary_key,

      --date info
      date_actual                                                         AS arr_week,
      subscription_start_month,
      subscription_end_month,

      --billing account info
      dim_billing_account_id,
      sold_to_country,
      billing_account_name,
      billing_account_number,
      ssp_channel,
      po_required,
      auto_pay,
      default_payment_method_type,

      -- crm account info
      dim_crm_account_id,
      crm_account_name,
      dim_parent_crm_account_id,
      parent_crm_account_name,
      parent_crm_account_sales_segment,
      parent_crm_account_sales_segment_legacy,
      parent_crm_account_industry,
      crm_account_employee_count_band,
      health_score_color,
      health_number,
      is_jihu_account,
      parent_crm_account_lam,
      parent_crm_account_lam_dev_count,
      parent_crm_account_business_unit,
      parent_crm_account_geo,
      parent_crm_account_region,
      parent_crm_account_area,
      parent_crm_account_role_type,
      parent_crm_account_territory,
      parent_crm_account_max_family_employee,
      parent_crm_account_upa_country,
      parent_crm_account_upa_state,
      parent_crm_account_upa_city,
      parent_crm_account_upa_street,
      parent_crm_account_upa_postal_code,
      crm_account_employee_count,

      --subscription info
      dim_subscription_id,
      dim_subscription_id_original,
      subscription_status,
      subscription_sales_type,
      subscription_name,
      subscription_name_slugify,
      oldest_subscription_in_cohort,
      subscription_lineage,
      subscription_cohort_month,
      subscription_cohort_quarter,
      billing_account_cohort_month,
      billing_account_cohort_quarter,
      crm_account_cohort_month,
      crm_account_cohort_quarter,
      parent_account_cohort_month,
      parent_account_cohort_quarter,
      auto_renew_native_hist,
      auto_renew_customerdot_hist,
      turn_on_cloud_licensing,
      turn_on_operational_metrics,
      contract_operational_metrics,
      contract_auto_renewal,
      turn_on_auto_renewal,
      contract_seat_reconciliation,
      turn_on_seat_reconciliation,
      invoice_owner_account,
      creator_account,
      was_purchased_through_reseller,

      --product info
      dim_product_detail_id,
      product_tier_name,
      product_delivery_type,
      product_deployment_type,
      product_category,
      product_rate_plan_category,
      product_ranking,          
      service_type,
      product_rate_plan_name,
      is_licensed_user,
      is_arpu,

      -- MRR values
      unit_of_measure,
      mrr,
      arr,
      quantity
    FROM joined_with_extra_fields
 )

 SELECT *
 FROM final