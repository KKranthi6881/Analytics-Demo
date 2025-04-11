WITH source AS (

    SELECT 
      *,
      IFF((LOWER(last_name) LIKE '%integration%') 
      AND NOT zuora_user_id='2c92a00f759c7a400175ae4c4351215f', 1, 0) AS is_integration_user
    FROM {{ref('zuora_query_api_users_source')}}

)

SELECT *
FROM source
