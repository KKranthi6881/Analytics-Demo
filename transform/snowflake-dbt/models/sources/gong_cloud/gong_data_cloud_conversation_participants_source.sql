WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','conversation_participants') }}
),

renamed AS (
  SELECT
    name::STRING                                    AS name,
    email_address::STRING                           AS email_address,
    phone_number::STRING                            AS phone_number,
    associated_object_type::STRING                  AS associated_object_type,
    speaker_id::NUMBER                              AS speaker_id,
    mapped_fields_snapshot::VARIANT                 AS mapped_fields_snapshot,
    fields_snapshot::VARIANT                        AS fields_snapshot,
    conversation_key::STRING                        AS conversation_key,
    affiliation::STRING                             AS affiliation,
    type::STRING                                    AS type,
    invitee_status::STRING                          AS invitee_status,
    user_id::STRING                                 AS user_id,
    associated_object_id::STRING                    AS associated_object_id,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed