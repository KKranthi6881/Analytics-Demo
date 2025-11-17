WITH source AS (

    SELECT *
    FROM {{ source('customers', 'customers_db_subscription_wallets') }}

), renamed AS (

    SELECT
      id::NUMBER                       AS subscription_wallet_id,
      category::VARCHAR                AS wallet_category,
      balance::NUMBER                  AS wallet_balance,
      created_at::TIMESTAMP            AS created_at,
      updated_at::TIMESTAMP            AS updated_at,
      subscription_name::VARCHAR       AS subscription_name,
      metadata::VARIANT                AS metadata
    FROM source

)

SELECT *
FROM renamed
