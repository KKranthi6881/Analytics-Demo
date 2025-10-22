WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','conversation_contexts') }}
),

renamed AS (
  SELECT
    fields_snapshot::VARIANT AS fields_snapshot,
    mapped_fields_snapshot::VARIANT AS mapped_fields_snapshot,
    real_run_time::TIMESTAMP_TZ AS real_run_time,
                    conversation_key::VARCHAR AS conversation_key,
    object_id::VARCHAR AS object_id,
    object_type::VARCHAR AS object_type,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed