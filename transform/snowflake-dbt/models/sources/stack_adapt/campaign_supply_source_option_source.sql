WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'campaign_supply_source_option') }}

), renamed AS (

    SELECT
      campaign_id              AS campaign_id,
      supply_source_option_id  AS supply_source_option_id,
      _fivetran_deleted        AS fivetran_deleted,
      _fivetran_synced         AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY campaign_id, supply_source_option_id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed