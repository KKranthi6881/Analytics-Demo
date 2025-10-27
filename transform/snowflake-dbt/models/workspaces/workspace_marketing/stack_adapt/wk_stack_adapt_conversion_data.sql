WITH source AS (
  SELECT *
  FROM {{ ref('driveload_stack_adapt_conversion_data_source') }}
)

SELECT * FROM source