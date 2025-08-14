WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'retargeting_audience') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    id::NUMBER                                AS retargeting_audience_id,
    name::VARCHAR                             AS retargeting_audience_name,
    description::VARCHAR                      AS retargeting_audience_description,
    advertiser_restricted::BOOLEAN            AS is_advertiser_restricted,
    required_frequency::NUMBER                AS required_frequency,
    post_time::NUMBER                         AS post_time,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed