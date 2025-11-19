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
    name::VARCHAR AS participant_name,
    email_address::VARCHAR AS participant_email_address,
    phone_number::VARCHAR AS participant_phone_number,
    associated_object_type::VARCHAR AS associated_object_type,
    speaker_id::NUMBER AS speaker_id,
    mapped_fields_snapshot::VARIANT AS mapped_fields_snapshot,
    fields_snapshot::VARIANT AS fields_snapshot,
    source.conversation_key::VARCHAR AS conversation_key,
    affiliation::VARCHAR AS participant_affiliation,
    type::VARCHAR AS participant_type,
    invitee_status::VARCHAR AS participant_invitee_status,
    user_id::VARCHAR AS user_id,
    associated_object_id::VARCHAR AS associated_object_id,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source
  INNER JOIN call_dates ON call_dates.conversation_key = source.conversation_key

)

SELECT * FROM renamed