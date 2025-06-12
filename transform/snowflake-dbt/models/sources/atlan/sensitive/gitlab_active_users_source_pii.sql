WITH source AS (

    SELECT *
    FROM {{ source('atlan', 'gitlab_active_users') }}

), renamed AS (

    SELECT
      active_date::TIMESTAMP    AS active_date,
      account_name::VARCHAR     AS account_name,
      email::VARCHAR            AS email,
      username::VARCHAR         AS username,
      event_count::INT          AS event_count

    FROM source

)

SELECT *
FROM renamed