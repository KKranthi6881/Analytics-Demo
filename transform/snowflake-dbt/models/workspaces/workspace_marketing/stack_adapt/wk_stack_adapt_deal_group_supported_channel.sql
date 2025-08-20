WITH source AS (
  SELECT *
  FROM {{ ref('deal_group_supported_channel_source') }}
)

SELECT * FROM source