WITH source AS (

    SELECT *
    FROM {{ source('customers', 'customers_db_wallet_allocations') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC) = 1

), renamed AS (

    SELECT DISTINCT
      id::NUMBER                       AS wallet_allocation_id,
      consumer_wallet_id::NUMBER       AS consumer_wallet_id,
      subscription_wallet_id::NUMBER   AS subscription_wallet_id,
      amount::NUMBER                   AS amount,
      created_at::TIMESTAMP            AS created_at,
      updated_at::TIMESTAMP            AS updated_at
    FROM source

)

SELECT *
FROM renamed
