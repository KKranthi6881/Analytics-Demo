WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'group_all_campaign') }}

), renamed AS (

    SELECT
      campaign_group_id     AS campaign_group_id,
      campaign_id           AS campaign_id,
      _fivetran_deleted     AS fivetran_deleted,
      _fivetran_synced      AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY campaign_group_id, campaign_id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed