WITH source AS (

  SELECT *
  FROM {{ source('gong_cloud','conversation_participants') }}

), call_dates AS (
  -- Required to retrieve the dates that the transcripts are for.
  SELECT DISTINCT
    conversation_key, 
    effective_start_datetime    
  FROM  {{ source('gong_cloud','calls') }}
  WHERE effective_start_datetime >= DATEADD('YEAR', -1, GETDATE())

), renamed AS (

  SELECT
    name::VARCHAR,
    email_address::VARCHAR,
    phone_number::VARCHAR,
    associated_object_type::VARCHAR,
    speaker_id::NUMBER,
    mapped_fields_snapshot::VARIANT,
    fields_snapshot::VARIANT,
    source.conversation_key::VARCHAR AS conversation_key,
    affiliation::VARCHAR,
    type::VARCHAR,
    invitee_status::VARCHAR,
    user_id::VARCHAR,
    associated_object_id::VARCHAR,
    row_id::VARCHAR as row_id,
    is_deleted::BOOLEAN as is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  INNER JOIN call_dates ON call_dates.conversation_key = source.conversation_key

)

SELECT * FROM renamed