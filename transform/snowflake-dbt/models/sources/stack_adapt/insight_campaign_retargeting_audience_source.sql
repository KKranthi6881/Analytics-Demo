WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'retargeting_audience') }}

), renamed AS (

    SELECT
      id                    AS retargeting_audience_id,
      advertiser_restricted AS advertiser_restricted,
      name                  AS retargeting_audience_name,
      required_frequency    AS required_frequency,
      post_time             AS post_time,
      _fivetran_deleted     AS fivetran_deleted,
      _fivetran_synced      AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed