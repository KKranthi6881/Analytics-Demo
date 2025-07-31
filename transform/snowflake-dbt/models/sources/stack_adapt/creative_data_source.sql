WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'creative_data') }}

), renamed AS (

    SELECT
      id                  as creative_data_id,
      creative_id         as creative_id,
      file_name           as file_name,
      width               as width,
      url                 as url,
      height              as height,
      _fivetran_deleted   as fivetran_deleted,
      _fivetran_synced    as fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed