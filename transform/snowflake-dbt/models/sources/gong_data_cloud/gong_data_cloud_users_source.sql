WITH source AS (
  SELECT *
  FROM {{ source('gong_data_cloud','users') }}
),

renamed AS (
  SELECT
    email_address::STRING                           AS email_address,
    first_name::STRING                              AS first_name,
    last_name::STRING                               AS last_name,
    time_zone::STRING                               AS time_zone,
    locale::STRING                                  AS locale,
    manager_id::STRING                              AS manager_id,
    title::STRING                                   AS title,
    active::BOOLEAN                                 AS active,
    licensed::BOOLEAN                               AS licensed,
    should_record_web_conference_calls::BOOLEAN     AS should_record_web_conference_calls,
    should_sync_emails::BOOLEAN                     AS should_sync_emails,
    should_import_telephony_calls::BOOLEAN          AS should_import_telephony_calls,
    user_id::STRING                                 AS user_id,
    valid_to_datetime::TIMESTAMP_NTZ                AS valid_to_datetime,
    valid_from_datetime::TIMESTAMP_NTZ              AS valid_from_datetime,
    row_id::STRING                                  AS row_id,
    is_deleted::BOOLEAN                             AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ             AS etl_modified_datetime
  FROM source
)

SELECT * FROM renamed