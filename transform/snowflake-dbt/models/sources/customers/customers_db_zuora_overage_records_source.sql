WITH source AS (

    SELECT *
    FROM {{ source('customers', 'customers_db_zuora_overage_records') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC) = 1

), renamed AS (

    SELECT DISTINCT
      id::NUMBER                       AS zuora_overage_record_id,
      subscription_name::VARCHAR       AS subscription_name,
      overage_amount::NUMBER           AS overage_amount,
      overage_date::DATE               AS overage_date,
      created_at::TIMESTAMP            AS created_at,
      updated_at::TIMESTAMP            AS updated_at
    FROM source

)

SELECT *
FROM renamed
