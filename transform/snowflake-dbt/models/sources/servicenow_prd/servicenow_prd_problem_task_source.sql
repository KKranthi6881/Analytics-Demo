WITH source AS (
  SELECT *
  FROM {{ source('servicenow_prd','problem_task') }}
),

renamed AS (
  SELECT
    sys_id::VARCHAR              AS sys_id,
    problem_id::VARCHAR          AS problem_id,
    short_description::VARCHAR   AS short_description,
    description::VARCHAR         AS description,
    state::VARCHAR               AS state,
    priority::NUMBER             AS priority,
    assigned_to::VARCHAR         AS assigned_to,
    assignment_group::VARCHAR    AS assignment_group,
    sys_created_on::TIMESTAMP    AS sys_created_on,
    sys_updated_on::TIMESTAMP    AS sys_updated_on,
    sys_created_by::VARCHAR      AS sys_created_by,
    sys_updated_by::VARCHAR      AS sys_updated_by,
    due_date::TIMESTAMP          AS due_date,
    work_notes::VARCHAR          AS work_notes,
    active::BOOLEAN              AS active,
    close_notes::VARCHAR         AS close_notes,
    _fivetran_synced::TIMESTAMP  AS _fivetran_synced
  FROM source
)

SELECT *
FROM renamed