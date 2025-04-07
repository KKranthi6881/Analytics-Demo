WITH source AS (

    SELECT *
    FROM {{ source('zuora_query_api', 'orderdeltamrr') }}

), renamed AS (

    SELECT

      "DELETED"::BOOLEAN                                                     AS is_deleted,  
      "Id"::TEXT                                                             AS order_delta_mrr_id,
      "StartDate"::DATE                                                      AS start_date,
      "EndDate"::DATE                                                        AS end_date,
      "GrossAmount"::NUMBER                                                  AS gross_mrr_amount,
      "NetAmount"::NUMBER                                                    AS net_mrr_amount,
      "OrderActionId"::TEXT                                                  AS order_action_id,
      "ChargeNumber"::TEXT                                                   AS charge_number,
      "RatePlanChargeId"::TEXT                                               AS rate_plan_charge_id,
      "ProductRatePlanChargeId"::TEXT                                        AS product_rate_plan_charge_id,
      TO_TIMESTAMP(CONVERT_TIMEZONE('UTC', "CreatedDate"))::TIMESTAMP        AS created_date,
      TO_TIMESTAMP(CONVERT_TIMEZONE('UTC', "UpdatedDate"))::TIMESTAMP        AS updated_date

    FROM source  
    
)

SELECT *
FROM renamed
