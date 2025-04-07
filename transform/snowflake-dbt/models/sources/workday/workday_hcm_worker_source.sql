WITH source AS (

  SELECT *
  FROM {{ source('workday_hcm','worker') }}
  WHERE NOT _fivetran_deleted

),

final AS (

  SELECT
    id::VARCHAR                             AS id,
    user_id::VARCHAR                        AS user_id,
    CASE 
        -- For manually created employees with 2-character prefix (e.g., "AB12345"), extract only the numeric portion
        WHEN user_id LIKE '[A-Za-z0-9][A-Za-z0-9]%' THEN SUBSTRING(user_id, 3, LEN(user_id)) 
        -- For purely numeric employee IDs, preserve the original format
        WHEN user_id NOT LIKE '%[^0-9]%' THEN user_id 
        -- For all other ID formats, maintain as-is
        ELSE user_id
    END AS employee_id,
    compensation_grade_id::VARCHAR          AS compensation_grade_id,
    compensation_grade_profile_id::VARCHAR  AS compensation_grade_profile_id
  FROM RAW.WORKDAY_HCM.WORKER
  -- Filter out contractor records which are identified by 'C-' prefix in their user_id
  WHERE NOT (STARTSWITH(user_id, 'C-'))

)

SELECT * EXCLUDE (user_id)
FROM final