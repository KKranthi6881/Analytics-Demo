WITH source AS (

  SELECT
    close_fiscal_quarter_name::VARCHAR AS close_fiscal_quarter_name,
    dim_crm_opportunity_id::VARCHAR    AS dim_crm_opportunity_id,
    dim_crm_account_id::VARCHAR        AS dim_crm_account_id,
    dim_parent_crm_account_id::VARCHAR AS dim_parent_crm_account_id,
    opportunity_name::VARCHAR          AS opportunity_name,
    stage_name::VARCHAR                AS stage_name,
    parent_crm_account_name::VARCHAR   AS parent_crm_account_name,
    subscription_start_date::DATE      AS subscription_start_date,
    subscription_type::VARCHAR         AS subscription_type,
    product_details::VARCHAR           AS product_details,
    intended_product_tier::VARCHAR     AS intended_product_tier,
    order_type::VARCHAR                AS order_type,
    segment::VARCHAR                   AS segment,
    product_category::VARCHAR          AS product_category,
    product_delivery_type::VARCHAR     AS product_delivery_type,
    geo::VARCHAR                       AS geo,
    opportunity_category::VARCHAR      AS opportunity_category,
    close_date::DATE                   AS close_date,
    close_month::DATE                  AS close_month,
    net_arr::INTEGER                   AS net_arr,
    paid_ft::VARCHAR                   AS paid_ft,
    product_type::VARCHAR              AS product_type,
    TRY_CAST(REGEXP_REPLACE(calc_quotes_charge_amount, '[^0-9.-]', '') AS FLOAT) AS calc_quotes_charge_amount,
    TRY_CAST(REGEXP_REPLACE(total_users, '[^0-9.-]', '') AS INTEGER)              AS total_users,
    _updated_at
  FROM {{ source('sheetload','new_prod_adjusted_opportunities') }}

)

SELECT *
FROM source
