WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'advertiser') }}

), renamed AS (

    SELECT
      id                  AS advertiser_id,
      name                AS advertiser_name,
      _fivetran_deleted   AS fivetran_deleted,
      _fivetran_synced    AS fivetran_synced
    FROM source

)

SELECT *
FROM renamed