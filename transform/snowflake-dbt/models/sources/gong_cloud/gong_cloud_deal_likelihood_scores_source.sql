WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','deal_likelihood_scores') }}
),

renamed AS (
  SELECT
    crm_deal_id::VARCHAR AS crm_deal_id,
    last_updated::TIMESTAMP_TZ AS last_updated_at,
    score::NUMBER AS deal_likelihood_score,
    score_category::VARCHAR AS deal_likelihood_score_category,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  WHERE last_updated_at >= DATEADD('YEAR', -1, GETDATE())

)

SELECT * FROM renamed