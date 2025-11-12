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
    email_address::VARCHAR,
    first_name::VARCHAR,
    last_name::VARCHAR,
    time_zone::VARCHAR,
    locale::VARCHAR,
    manager_id::VARCHAR,
    title::VARCHAR,
    active::BOOLEAN AS is_active,
    licensed::BOOLEAN AS is_licensed,
    should_record_web_conference_calls::BOOLEAN,
    should_sync_emails::BOOLEAN,
    should_import_telephony_calls::BOOLEAN,
    s.user_id::VARCHAR,
    valid_to_datetime::TIMESTAMP_NTZ AS valid_to_at,
    valid_from_datetime::TIMESTAMP_NTZ AS valid_from_at,
    row_id::VARCHAR AS row_id,
    is_deleted::BOOLEAN as is_deleted,
    etl_modified_datetime::TIMESTAMP_TZ AS etl_modified_at
  FROM source s 
  INNER JOIN max_dates md 
    ON s.user_id = md.user_id 
    AND s.valid_to_datetime = md.max_valid_to_at 
  WHERE valid_to_at >= DATEADD('YEAR', -1, GETDATE())
)

SELECT * FROM renamed