WITH source AS (
 
 SELECT *
 FROM {{ source('gong_cloud','user_conversation_gong_activities') }}

), renamed AS (
 
 SELECT
   conversation_key::VARCHAR AS conversation_key,
   user_id::VARCHAR AS user_id,
   gong_activity_datetime::TIMESTAMP_TZ AS gong_activity_datetime,
   gong_activity_type::VARCHAR AS gong_activity_type,
   row_id::VARCHAR AS row_id,
   is_deleted::BOOLEAN AS is_deleted,
   etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_datetime
 FROM source
 WHERE gong_activity_datetime >= DATEADD('YEAR', -1, GETDATE())

)

SELECT * FROM renamed