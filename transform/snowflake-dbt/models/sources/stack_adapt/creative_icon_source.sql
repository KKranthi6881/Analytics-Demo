WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'creative_icon') }}

), renamed AS (

    SELECT
      creative_id           AS creative_id,
      id                    AS creative_icon_id,
      file_name             AS file_name,
      width                 AS width,
      url                   AS url,
      height                AS height,
      _fivetran_deleted     AS fivetran_deleted,
      _fivetran_synced      AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY creative_id, id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed