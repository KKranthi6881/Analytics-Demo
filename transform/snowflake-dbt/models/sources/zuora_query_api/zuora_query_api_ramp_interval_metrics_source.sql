WITH source AS (

    SELECT *
    FROM {{ source('zuora_query_api', 'rampintervalmetrics') }}

), renamed AS (

    SELECT
      "Id"::TEXT                                                                AS ramp_interval_metric_id,
      "ChargeNumber"::TEXT                                                      AS charge_number,
      "ProductRatePlanChargeId"::TEXT                                           AS product_rate_plan_charge_id,
      "StartDate"::DATE                                                         AS start_date,
      "EndDate"::DATE                                                           AS end_date,
      "Quantity"::NUMBER                                                        AS quantity,
      "GrossTcb"::FLOAT                                                         AS gross_tcb,
      "NetTcb"::FLOAT                                                           AS net_tcb,
      "DiscountTcb"::FLOAT                                                      AS discount_tcb,
      "GrossTcv"::FLOAT                                                         AS gross_tcv,
      "NetTcv"::FLOAT                                                           AS net_tcv,
      "DiscountTcv"::FLOAT                                                      AS discount_tcv,
      "RampIntervalId"::TEXT                                                    AS ramp_interval_id,
      "RatePlanChargeId"::TEXT                                                  AS rate_plan_charge_id,
      "SubscriptionNumber"::TEXT                                                AS subscription_number,
      "CreatedById"::TEXT                                                       AS created_by_id,
      TO_TIMESTAMP(CONVERT_TIMEZONE('UTC', "CreatedDate"))::TIMESTAMP           AS created_date,
      "UpdatedById"::TEXT                                                       AS updated_by_id,
      "UpdatedDate"::DATETIME                                                   AS updated_date,
      TO_TIMESTAMP_NTZ(CAST(_uploaded_at AS INT))::TIMESTAMP                    AS uploaded_at
    FROM source

)

SELECT *
FROM renamed
