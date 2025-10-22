WITH source AS (
 SELECT *
 FROM {{ source('gong_cloud','meetings') }}
),

renamed AS (
 SELECT
   type::VARCHAR AS type,
   conversation_id::VARCHAR AS conversation_id,
   workspace_ids::ARRAY AS workspace_ids,
   call_id::VARCHAR AS call_id,
   call_conversation_key::VARCHAR AS call_conversation_key,
   created_datetime::TIMESTAMP_TZ AS created_datetime,
   modified_datetime::TIMESTAMP_TZ AS modified_datetime,
   start_datetime::TIMESTAMP_TZ AS start_datetime,
   end_datetime::TIMESTAMP_TZ AS end_datetime,
   organizer_user_id::NUMBER AS organizer_user_id,
   title::VARCHAR AS title,
   is_canceled::BOOLEAN AS is_canceled,
   is_recurring::BOOLEAN AS is_recurring,
   is_internal::BOOLEAN AS is_internal,
   is_all_day::BOOLEAN AS is_all_day,
   conversation_key::VARCHAR AS conversation_key,
   row_id::VARCHAR AS row_id,
   is_deleted::BOOLEAN AS is_deleted,
   etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_datetime
 FROM source
)

SELECT * FROM renamed