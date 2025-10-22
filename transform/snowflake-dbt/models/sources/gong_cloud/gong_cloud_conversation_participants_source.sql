WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','conversation_participants') }}
),

renamed AS (
  SELECT
    name::VARCHAR AS name,
    email_address::VARCHAR AS email_address,
    phone_number::VARCHAR AS phone_number,
    associated_object_type::VARCHAR AS associated_object_type,
    speaker_id::NUMBER AS speaker_id,
    mapped_fields_snapshot::VARIANT AS mapped_fields_snapshot,
    fields_snapshot::VARIANT AS fields_snapshot,
    conversation_key::VARCHAR AS conversation_key,
    affiliation::VARCHAR AS affiliation,
    type::VARCHAR AS type,
    invitee_status::VARCHAR AS invitee_status,
    user_id::VARCHAR AS user_id,
    associated_object_id::VARCHAR AS associated_object_id,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed