{{ config({
    "alias": "gitlab_dotcom_subscription_add_on_purchases_snapshots"
    })
}}

WITH source AS (

    SELECT *
    FROM {{ source('snapshots', 'gitlab_dotcom_subscription_add_on_purchases_snapshots') }}
    
), renamed as (

  SELECT
    id::NUMBER                                                      AS id,
    created_at::TIMESTAMP                                           AS created_at,
    updated_at::TIMESTAMP                                           AS updated_at,
    subscription_add_on_id::NUMBER                                  AS subscription_add_on_id,
    namespace_id::NUMBER                                            AS namespace_id,
    quantity::NUMBER                                                AS quantity,
    expires_on::TIMESTAMP                                           AS expires_on,
    purchase_xid::VARCHAR                                           AS purchase_xid,
    dbt_valid_from::TIMESTAMP                                       AS valid_from,
    dbt_valid_to::TIMESTAMP                                         AS valid_to
  FROM source
    
)

SELECT *
FROM renamed
