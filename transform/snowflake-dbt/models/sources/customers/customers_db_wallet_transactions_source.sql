WITH source AS (

    SELECT *
    FROM {{ source('customers', 'customers_db_wallet_transactions') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC) = 1

), renamed AS (

    SELECT
      id::NUMBER                        AS wallet_transaction_id,
      wallet_id::NUMBER                 AS wallet_id,
      amount::NUMBER                    AS amount,
      category::VARCHAR                 AS category,
      consumed_for_seat_id::NUMBER      AS consumer_id,
      expires_at::TIMESTAMP             AS expires_at,
      metadata::VARIANT                 AS metadata,
      created_at::TIMESTAMP             AS created_at,
      updated_at::TIMESTAMP             AS updated_at,
      wallet_type::VARCHAR              AS wallet_type
    FROM source

)

SELECT *
FROM renamed
