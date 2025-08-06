with base as (

    SELECT * 
    FROM {{ source('salesforce', 'user_role') }}

), renamed AS(

    SELECT

      -- ids
      id                                                                AS user_role_id,

      -- info
      developername                                                     AS user_role_name

    FROM base

)

SELECT *
FROM renamed