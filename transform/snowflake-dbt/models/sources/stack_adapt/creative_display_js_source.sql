WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'creative_display_js') }}

), renamed AS (

    SELECT
      creative_id           AS creative_id,
      index                 AS index,
      is_expandable         AS is_expandable,
      js_code_macro         AS js_code_macro,
      js_code               AS js_code,
      width                 AS width,
      height                AS height,
      _fivetran_deleted     AS fivetran_deleted,
      _fivetran_synced      AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY creative_id, index ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed