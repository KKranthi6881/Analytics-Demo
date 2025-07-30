WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'campaign_supply_source_option') }}

), renamed AS (

    SELECT
      campaign_id              AS campaign_id,
      supply_source_option_id  AS supply_source_option_id,
      _fivetran_deleted        AS fivetran_deleted,
      _fivetran_synced         AS fivetran_synced,
    FROM source

)

SELECT *
FROM renamed
