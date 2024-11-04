WITH source AS (

    SELECT *
    FROM {{ source('snapshots', 'zuora_product_rate_plan_charge_snapshots') }}

), renamed AS (
    SELECT
      id::TEXT                                                      AS charge_metrics_id,
      subscriptionowneraccountnumber::TEXT                          AS subscription_owner_account_number,
      invoiceowneraccountnumber::TEXT                               AS invoice_owner_account_number,
      subscriptionname::TEXT                                        AS subscription_name,
      chargenumber::TEXT                                            AS charge_number,
      rateplanchargeid::TEXT                                        AS rate_plan_charge_id,
      productid::TEXT                                               AS product_id,
      productrateplanid::TEXT                                       AS product_rate_plan_id,
      productrateplanchargeid::TEXT                                 AS product_rate_plan_charge_id,
      amendmentid::TEXT                                             AS amendment_id,
      amendmenttype::TEXT                                           AS amendment_type,
      TRY_TO_DATE(startdate::TEXT)                                  AS start_date,
      TRY_TO_DATE(enddate::TEXT)                                    AS end_date,
      mrrgrossamount::FLOAT                                         AS mrr_gross_amount,
      mrrnetamount::FLOAT                                           AS mrr_net_amount,
      mrrdiscountamount::FLOAT                                      AS mrr_discount_amount,
      tcvgrossamount::FLOAT                                         AS tcv_gross_amount,
      tcvnetamount::FLOAT                                           AS tcv_net_amount,
      tcvdiscountamount::FLOAT                                      AS tcv_discount_amount,
      currency::TEXT                                                AS currency,
      TO_TIMESTAMP(CONVERT_TIMEZONE('UTC', createddate))::TIMESTAMP AS created_date,
      TO_TIMESTAMP(CONVERT_TIMEZONE('UTC', updateddate))::TIMESTAMP AS updated_date,
      deleted::BOOLEAN                                              AS deleted,
      TO_TIMESTAMP_NTZ(_uploaded_at::INT)::TIMESTAMP                AS uploaded_at,

      -- snapshot metadata
      dbt_scd_id,
      dbt_updated_at,
      dbt_valid_from,
      dbt_valid_to

    FROM source
    
)

SELECT *
FROM renamed
