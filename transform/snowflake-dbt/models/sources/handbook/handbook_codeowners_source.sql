WITH cte_public AS (

  SELECT
    -- Extract fields from each flattened data array element
    flattened_data.value:group_name::STRING                AS group_name,
    LTRIM(flattened_data.value:handbook_path::STRING, '/') AS handbook_path,
    flattened_data.value:line_number::INTEGER              AS line_number,
    flattened_data.value:original_row::STRING              AS original_row,
    flattened_data.value:owner::STRING                     AS owner,
    flattened_data.value:owner_type::STRING                AS owner_type,
    'Public'                                               AS handbook_type,
    uploaded_at                                            AS updated_at

  FROM {{ source('codeowners', 'codeowners_public_handbook') }},

    -- Flatten the "data" array to create one row per array element
    LATERAL FLATTEN(input => jsontext:data) AS flattened_data
)
,
cte_internal AS (

  SELECT
    -- Extract fields from each flattened data array element
    flattened_data.value:group_name::STRING                AS group_name,
    LTRIM(flattened_data.value:handbook_path::STRING, '/') AS handbook_path,
    flattened_data.value:line_number::INTEGER              AS line_number,
    flattened_data.value:original_row::STRING              AS original_row,
    flattened_data.value:owner::STRING                     AS owner,
    flattened_data.value:owner_type::STRING                AS owner_type,
    'Internal'                                             AS handbook_type,
    uploaded_at                                            AS updated_at

  FROM {{ source('codeowners', 'codeowners_internal_handbook') }},

    -- Flatten the "data" array to create one row per array element
    LATERAL FLATTEN(input => jsontext:data) AS flattened_data
),

final AS (
  SELECT *
  FROM cte_public
  WHERE updated_at = (SELECT MAX(updated_at) FROM cte_public) --dedupe

  UNION ALL

  SELECT *
  FROM cte_internal
  WHERE updated_at = (SELECT MAX(updated_at) FROM cte_internal) --dedupe
)

SELECT *
FROM final
