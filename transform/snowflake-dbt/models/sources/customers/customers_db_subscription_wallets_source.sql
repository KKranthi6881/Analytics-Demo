WITH source AS (

    SELECT *
    FROM {{ source('customers', 'customers_db_subscription_wallets') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC) = 1

), renamed AS (

    SELECT DISTINCT
      id::NUMBER                       AS subscription_wallet_id,
      category::VARCHAR                AS category,
      balance::NUMBER                  AS balance,
      created_at::TIMESTAMP            AS created_at,
      updated_at::TIMESTAMP            AS updated_at,
      subscription_name::VARCHAR       AS subscription_name,
      metadata::VARIANT                AS metadata
    FROM source

)

SELECT *
FROM renamed
