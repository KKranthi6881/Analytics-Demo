
WITH source AS (

  SELECT *
  FROM {{ ref('customers_db_community_program_proxy_id_verifications_source') }}

)

SELECT *
FROM source


