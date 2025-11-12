WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','deal_likelihood_scores') }}
),

renamed AS (
  SELECT
    crm_deal_id::VARCHAR,
    last_updated::TIMESTAMP_TZ AS last_updated_at,
    score::NUMBER,
    score_category::VARCHAR,
    row_id::VARCHAR as row_id,
    is_deleted::BOOLEAN as is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE last_updated_at >= DATEADD('YEAR', -1, GETDATE())

)

SELECT * FROM renamed