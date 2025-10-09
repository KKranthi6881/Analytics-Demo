WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','deal_likelihood_scores') }}
),

renamed AS (
  SELECT
    crm_deal_id::STRING                             AS crm_deal_id,
    last_updated::TIMESTAMP_TZ                      AS last_updated,
    score::NUMBER                                   AS score,
    score_category::STRING                          AS score_category,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed