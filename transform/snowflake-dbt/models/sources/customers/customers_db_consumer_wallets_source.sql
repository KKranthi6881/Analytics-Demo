WITH source AS (

    SELECT *
    FROM {{ source('customers', 'customers_db_consumer_wallets') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC) = 1

), renamed AS (

    SELECT DISTINCT
      id::NUMBER                       AS consumer_wallet_id,
      customer_id::NUMBER              AS customer_id,
      balance::NUMBER                  AS balance,
      created_at::TIMESTAMP            AS created_at,
      updated_at::TIMESTAMP            AS updated_at
    FROM source

)

SELECT *
FROM renamed
