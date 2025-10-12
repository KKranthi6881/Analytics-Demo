WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','call_recordings') }}
),

renamed AS (
  SELECT
    duration::NUMBER                                AS duration,
    start_datetime::TIMESTAMP_TZ                    AS start_datetime,
    end_timetime::TIMESTAMP_TZ                      AS end_datetime,
    media_type::STRING                              AS media_type,
    language::STRING                                AS language,
    conversation_key::STRING                        AS conversation_key,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed