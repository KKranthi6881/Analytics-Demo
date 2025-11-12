WITH source AS (

    SELECT *
    FROM {{ source('customers', 'customers_db_wallet_allocations') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC) = 1

), renamed AS (

    SELECT DISTINCT
      id::NUMBER                       AS wallet_allocation_id,
      transaction_id::NUMBER           AS transaction_id,
      source_transaction_id::NUMBER    AS source_transaction_id,
      amount::NUMBER                   AS amount,
      created_at::TIMESTAMP            AS created_at,
      updated_at::TIMESTAMP            AS updated_at,
      wallet_id::NUMBER                AS wallet_id,
      wallet_type::VARCHAR             AS wallet_type
    FROM source

)

SELECT *
FROM renamed
