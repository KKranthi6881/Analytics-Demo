WITH source AS (
  SELECT *
  FROM {{ source('servicenow_prd','incident_task') }}
),

renamed AS (
  SELECT
    sys_id::VARCHAR             AS sys_id,
    incident_id::VARCHAR        AS incident_id,
    short_description::VARCHAR  AS short_description,
    state::VARCHAR              AS state,
    assigned_to::VARCHAR        AS assigned_to,
    assignment_group::VARCHAR   AS assignment_group,
    _fivetran_synced::TIMESTAMP AS _fivetran_synced
  FROM source
)

SELECT *
FROM renamed