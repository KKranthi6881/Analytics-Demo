WITH source AS (
  SELECT *
  FROM {{ source('gong_cloud','users') }}
), 

max_dates AS (
  SELECT 
    user_id, 
    MAX(valid_to_datetime) AS max_valid_to_at
  FROM source
  WHERE NOT is_deleted
  GROUP BY 1 
), 

renamed AS (
  SELECT
    email_address::VARCHAR AS user_email_address,
    first_name::VARCHAR AS user_first_name,
    last_name::VARCHAR AS user_last_name,
    time_zone::VARCHAR AS user_time_zone,
    locale::VARCHAR AS user_locale,
    manager_id::VARCHAR AS manager_id,
    title::VARCHAR AS user_title,
    active::BOOLEAN AS is_active,
    licensed::BOOLEAN AS is_licensed,
    should_record_web_conference_calls::BOOLEAN AS should_record_web_conference_calls,
    should_sync_emails::BOOLEAN AS should_sync_emails,
    should_import_telephony_calls::BOOLEAN AS should_import_telephony_calls,
    s.user_id::VARCHAR AS user_id,
    valid_to_datetime::TIMESTAMP_NTZ AS valid_to_at,
    valid_from_datetime::TIMESTAMP_NTZ AS valid_from_at,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN AS is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source s 
  INNER JOIN max_dates md 
    ON s.user_id = md.user_id 
    AND s.valid_to_datetime = md.max_valid_to_at 
  WHERE valid_to_at >= DATEADD('YEAR', -1, GETDATE())
)

SELECT * FROM renamed