WITH source AS (

    SELECT *
    FROM {{ source('customers', 'customers_db_subscription_wallets') }}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY updated_at DESC) = 1

), renamed AS (

    SELECT DISTINCT
      id::NUMBER                       AS subscription_wallet_id,
      subscription_name::VARCHAR       AS subscription_name,
      balance::NUMBER                  AS balance,
      created_at::TIMESTAMP            AS created_at,
      updated_at::TIMESTAMP            AS updated_at
    FROM source

)

SELECT *
FROM renamed
