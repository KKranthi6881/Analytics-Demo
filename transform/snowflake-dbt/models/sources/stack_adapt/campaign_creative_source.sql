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

)

SELECT *
FROM renamed