WITH source AS (
 
 SELECT *
 FROM {{ source('gong_cloud','user_conversation_gong_activities') }}

), renamed AS (
 
 SELECT
   conversation_key::VARCHAR,
   user_id::VARCHAR,
   gong_activity_datetime::TIMESTAMP_TZ,
   gong_activity_type::VARCHAR,
   row_id::VARCHAR as row_id,
   is_deleted::BOOLEAN as is_deleted,
   etl_modified_datetime::TIMESTAMP_TZ
 FROM source
 WHERE gong_activity_datetime >= DATEADD('YEAR', -1, GETDATE())

)

SELECT * FROM renamed