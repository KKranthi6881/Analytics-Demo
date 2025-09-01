WITH gitlab_pto_source AS (

    -- Deel absence data for 2023-12-31 or earlier
    SELECT *
    FROM {{ ref('gitlab_pto_source') }}

),

workday_absence_source AS (

    -- Workday absence data for 2024-01-01 onward
    SELECT *
    FROM {{ ref('workday_absence_source') }}

),

map_employee_id AS (

    -- Map bamboohr employee ids to workday ids
    SELECT *
    FROM {{ ref('map_employee_id') }}

),

deel_absence AS (

    -- Format legacy Deel data to match Workday
    SELECT 
        deel.*,
        COALESCE(map.wk_employee_id, deel.hr_employee_id)::VARCHAR    AS employee_id,          -- Workday employee ids
        CASE                                                                          
            WHEN pto_type_name = 'Vacation' 
                THEN 'Paid Time Off'
            WHEN pto_type_name = 'Family and Friends Day' 
                THEN 'Friends and Family Days'
            WHEN pto_type_name = 'Public Service / Volunteer' 
                THEN 'Volunteer'
            WHEN pto_type_name = 'On-Call Time in Lieu' 
                THEN 'Time Off in Lieu'
            ELSE pto_type_name
        END                                                           AS adj_pto_type_name,    -- Adjust pto names to align with Workday
        'deel'                                                        AS source_system          -- Data source reference for union downstream
    FROM prep.gitlab_pto.gitlab_pto_source deel
    LEFT JOIN map_employee_id map
        ON deel.hr_employee_id = map.bhr_employee_id
    WHERE pto_status = 'AP'                                           -- Approved pto only
        AND COALESCE(pto_group_type, '') != 'EXL'                     -- Exclude extended leaves
        AND DATEDIFF('Day', start_date, end_date) + 1 < 25            -- Exclude extended leaves not marked as extended leaves
        AND NOT DAYNAME(pto_date) IN ('Sat','Sun')                    -- Exclude weekends
        AND end_date < '2024-01-01'                                   -- Exclude workday data; this is the cutover
        AND NOT COALESCE(pto_type_name, '') IN (
            'CEO Shadow Program',
            'Conference',
            'Customer Visit',
            'Public Emergency')                                       -- These types are not considered pto in workday anymore
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY employee_id, pto_date, total_hours 
        ORDER BY GREATEST(pto_created_at, '1900-01-01') DESC,         -- pto_created_at is not populated for all records
            end_date DESC,
            pto_uuid) = 1                                             -- Remove duplicate submissions for the same day
            
),
    
workday_absence AS (

    -- Filter to Workday absence records used in reporting
    SELECT 
        *,
        CASE 
            WHEN time_off_reason = 'Volunteering'                     -- Volunteer is now a time_off_type
                THEN 'Volunteer'
            ELSE time_off_type
        END                                                           AS adj_time_off_type,
        'workday'                                                     AS source_system
    FROM workday_absence_source
    WHERE _fivetran_deleted = FALSE
        AND datetime_approved IS NOT NULL                             -- Approved pto only
        AND COALESCE(time_off_reason, '') != 'Public Emergency'       -- Not considered pto in workday anymore
      
),
    
blended_absence AS (

    SELECT 
        employee_id,
        worker_workday_id,
        absence_workday_id,
        time_off_date,
        adj_time_off_type                                             AS time_off_type,
        time_off_reason,
        LEAST(hours_taken, scheduled_work_hours)                      AS hours_taken,          -- Some requests exceed day length but shouldn't
        scheduled_work_hours,
        fte_percent,
        datetime_approved,
        country,
        IFF(hours_taken >= scheduled_work_hours, 'Days', 'Hours')     AS units_requested,      -- Flag if full or partial day requested
        LEAST(DIV0(hours_taken, scheduled_work_hours), 1)             AS time_off_day_percent, -- Standardized percentage of work day requested
        source_system
    FROM workday_absence 
    QUALIFY MIN(units_requested) OVER (
        PARTITION BY employee_id, time_off_date) = units_requested    -- Hours and days request can be submitted on same day. Prioritize days.
    
    UNION ALL
    
    SELECT 
        employee_id,
        employee_uuid                                                 AS worker_workday_id,
        pto_uuid                                                      AS absence_workday_id,
        pto_date                                                      AS time_off_date,
        adj_pto_type_name                                             AS time_off_type,
        ''                                                            AS time_off_reason,
        total_hours                                                   AS hours_taken,
        employee_day_length                                           AS scheduled_work_hours,
        1::FLOAT                                                      AS fte_percent,
        pto_created_at                                                AS datetime_approved,
        ''                                                            AS country,
        IFF(hours_taken >= scheduled_work_hours, 'Days', 'Hours')     AS units_requested,
        LEAST(DIV0(hours_taken, scheduled_work_hours), 1)             AS time_off_day_percent,
        source_system
    FROM deel_absence
    
)

SELECT * EXCLUDE (units_requested)
FROM blended_absence
ORDER BY 
    employee_id,
    time_off_date DESC
