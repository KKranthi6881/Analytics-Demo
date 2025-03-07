WITH source AS (
  SELECT *
  FROM {{ source('servicenow_prd','sla') }}
),

renamed AS (
  SELECT
    sys_id::VARCHAR                     AS sys_id,
    task::VARCHAR                       AS task,
    task_type::VARCHAR                  AS task_type,
    sla_definition::VARCHAR             AS sla_definition,
    start_time::TIMESTAMP               AS start_time,
    end_time::TIMESTAMP                 AS end_time,
    time_left::VARCHAR                  AS time_left,
    percentage::NUMBER                  AS percentage,
    duration::VARCHAR                   AS duration,
    business_duration::VARCHAR          AS business_duration,
    pause_duration::VARCHAR             AS pause_duration,
    pause_time::TIMESTAMP               AS pause_time,
    breach_time::TIMESTAMP              AS breach_time,
    stage::VARCHAR                      AS stage,
    has_breached::BOOLEAN               AS has_breached,
    active::BOOLEAN                     AS active,
    sys_created_on::TIMESTAMP           AS sys_created_on,
    sys_updated_on::TIMESTAMP           AS sys_updated_on,
    sys_created_by::VARCHAR             AS sys_created_by,
    sys_updated_by::VARCHAR             AS sys_updated_by,
    schedule::VARCHAR                   AS schedule,
    timezone::VARCHAR                   AS timezone,
    planned_end_time::TIMESTAMP         AS planned_end_time,
    original_breach_time::TIMESTAMP     AS original_breach_time,
    business_time_left::VARCHAR         AS business_time_left,
    business_percentage::NUMBER         AS business_percentage,
    pause_reason::VARCHAR               AS pause_reason,
    pause_schedule::VARCHAR             AS pause_schedule,
    sys_class_name::VARCHAR             AS sys_class_name,
    agreement_type::VARCHAR             AS agreement_type,
    sys_domain::VARCHAR                 AS sys_domain,
    pause_start::TIMESTAMP              AS pause_start,
    workflow_state::VARCHAR             AS workflow_state,
    stop_trigger::VARCHAR               AS stop_trigger,
    start_time_conditions::VARCHAR      AS start_time_conditions,
    business_calculated_on::TIMESTAMP   AS business_calculated_on,
    created_triggers::VARCHAR           AS created_triggers,
    priority::NUMBER                    AS priority,
    contract::VARCHAR                   AS contract,
    work_notes::VARCHAR                 AS work_notes,
    business_calendar::VARCHAR          AS business_calendar,
    task_value::VARCHAR                 AS task_value,
    _fivetran_synced::TIMESTAMP         AS _fivetran_synced
  FROM source
)

SELECT *
FROM renamed