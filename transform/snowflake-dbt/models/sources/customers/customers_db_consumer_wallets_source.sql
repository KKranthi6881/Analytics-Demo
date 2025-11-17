WITH source AS (

    SELECT *
    FROM {{ source('customers', 'customers_db_consumer_wallets') }}

), renamed AS (

    SELECT
      id::NUMBER                       AS consumer_wallet_id,
      consumer_id::NUMBER              AS consumer_id,
      category::VARCHAR                AS wallet_category,
      balance::NUMBER                  AS wallet_balance,
      created_at::TIMESTAMP            AS created_at,
      updated_at::TIMESTAMP            AS updated_at,
      metadata::VARIANT                AS metadata
    FROM source

)

SELECT *
FROM renamed
