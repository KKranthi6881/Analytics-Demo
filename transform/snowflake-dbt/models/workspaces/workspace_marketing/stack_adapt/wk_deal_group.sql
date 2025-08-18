WITH source AS (
  SELECT *
  FROM {{ ref('deal_group_source') }}
)

SELECT * FROM source