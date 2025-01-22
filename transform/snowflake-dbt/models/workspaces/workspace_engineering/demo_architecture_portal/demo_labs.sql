WITH source AS (

  SELECT *
  FROM {{ ref('demo_architecture_portal') }}

)

SELECT *
FROM source