WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'custom_segment_option') }}

), renamed AS (

    SELECT
      identifier            AS identifier,
      name                  AS custom_segment_option_name,
      _fivetran_deleted     AS fivetran_deleted,
      _fivetran_synced      AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY identifier, name ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed