WITH source AS (

    SELECT 
      *,
      IFF((LOWER(last_name) LIKE '%integration%') 
      AND (email!='svc_ZuoraSFDC_integration@gitlab.com' AND zuora_user_id!='2c92a00f759c7a400175ae4c4351215f') 
      AND (zuora_user_id!='2c92a0107bde3653017bf00cd8a86d5a' AND email!='svc_zuora_fulfillment_int@gitlab.com '), 1, 0) AS is_integration_user
    FROM {{ref('zuora_query_api_users_source')}}

)

SELECT *
FROM source
