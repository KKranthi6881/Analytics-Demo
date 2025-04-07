WITH source AS (

  SELECT *
  FROM {{ source('workday','time_off') }}
  WHERE NOT _fivetran_deleted

),

absence AS (

  SELECT
    CASE 
        -- For manually created employees with 2-character prefix (e.g., "AB12345"), extract only the numeric portion
        WHEN employee_id LIKE '[A-Za-z0-9][A-Za-z0-9]%' THEN SUBSTRING(employee_id, 3, LEN(employee_id)) 
        -- For purely numeric employee IDs, preserve the original format
        WHEN employee_id NOT LIKE '%[^0-9]%' THEN employee_id 
        -- For all other ID formats, maintain as-is
        ELSE employee_id
    END AS employee_id,
    worker_workday_id,
    d.value['Absence_Workday_ID']::VARCHAR      AS absence_workday_id,
    d.value['Time_Off_Date']::DATE              AS time_off_date,
    d.value['Time_Off_Type']::VARCHAR           AS time_off_type,
    d.value['Reason']::VARCHAR                  AS time_off_reason,
    d.value['Hours_Taken']::NUMERIC             AS hours_taken,
    d.value['Scheduled_Work_Hours']::NUMERIC    AS scheduled_work_hours,
    d.value['FTE']::FLOAT                       AS fte_percent,
    d.value['Date_and_Time_Approved']::DATETIME AS datetime_approved,
    d.value['Country']::VARCHAR                 AS country,
    _fivetran_synced,
    _fivetran_deleted
  FROM source
  INNER JOIN LATERAL FLATTEN(INPUT => PARSE_JSON(time_off_details_group)) AS d
  WHERE NOT (STARTSWITH(employee_id, 'C-'))

)

SELECT *
FROM absence
WHERE hours_taken > 0            --0 for cancelled requests
  AND scheduled_work_hours > 0   --0 for team members who terminated prior to time off date
