WITH source AS (

    SELECT *
    FROM {{ source('customers', 'customers_db_zuora_overage_records') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC) = 1

), renamed AS (

    SELECT
      id::NUMBER                          AS zuora_overage_record_id,
      created_at::TIMESTAMP               AS created_at,
      updated_at::TIMESTAMP               AS updated_at,
      zuora_overage_submission_id::NUMBER AS zuora_overage_submission_id,
      quantity::NUMBER                    AS quantity,
      committed_quantity::NUMBER          AS committed_quantity,
      billing_month::VARCHAR              AS billing_month,
      start_date::DATE                    AS start_date,
      end_date::DATE                      AS end_date,
      zuora_subscription_id::VARCHAR      AS zuora_subscription_id,
      subscription_name::VARCHAR          AS subscription_name,
      zuora_account_number::VARCHAR       AS billing_account_number,
      charge_number::VARCHAR              AS rate_plan_charge_number,
      uom::VARCHAR                        AS uom,
      unique_key::VARCHAR                 AS zuora_overage_record_unique_key
    FROM source

)

SELECT *
FROM renamed
