WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'campaign_creative') }}

), renamed AS (

    SELECT
      campaign_id                   AS campaign_id ,
	  creative_id                   AS creative_id ,
	  _fivetran_deleted             AS fivetran_deleted,
	  _fivetran_synced              AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY campaign_id, creative_id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed