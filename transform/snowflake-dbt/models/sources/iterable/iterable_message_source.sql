WITH source AS (
  
   SELECT *
   FROM {{ source('iterable','message_type') }}
 
), final AS (

    SELECT
        id::VARCHAR                         AS message_id,
        updated_at::TIMESTAMP               AS message_updated_at,
        created_at::TIMESTAMP               AS message_created_at,
        channel_id::VARCHAR                 AS message_channel_id,
        rate_limit_per_minute::VARCHAR      AS message_rate_limit_per_minute,
        frequency_cap::VARCHAR              AS message_frequency_cap,
        subscription_policy::VARCHAR        AS message_subscription_policy,
        name::VARCHAR                       AS message_name
    FROM source

)

SELECT *
FROM final