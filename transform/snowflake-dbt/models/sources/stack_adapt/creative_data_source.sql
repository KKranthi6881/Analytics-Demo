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

)

SELECT *
FROM renamed
