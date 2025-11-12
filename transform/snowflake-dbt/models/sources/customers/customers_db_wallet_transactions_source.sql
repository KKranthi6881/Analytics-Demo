WITH source AS (

    SELECT *
    FROM {{ source('customers', 'customers_db_wallet_transactions') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC) = 1

), renamed AS (

    SELECT DISTINCT
      id::NUMBER                       AS wallet_transaction_id,
      wallet_id::NUMBER                AS wallet_id,
      wallet_type::VARCHAR             AS wallet_type,
      amount::NUMBER                   AS amount,
      transaction_type::VARCHAR        AS transaction_type,
      created_at::TIMESTAMP            AS created_at,
      updated_at::TIMESTAMP            AS updated_at
    FROM source

)

SELECT *
FROM renamed
