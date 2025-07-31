WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'conversion_tracker') }}

), renamed AS (

    SELECT
      id                AS conversion_tracker_id,
      name              AS conversion_tracker_name,
      user_id           AS user_id,
      conv_type         AS conv_type,
      count_type        AS count_type,
      description       AS description,
      _fivetran_deleted AS fivetran_deleted,
      _fivetran_synced  AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed