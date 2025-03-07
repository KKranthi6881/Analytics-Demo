WITH source AS (
  SELECT *
  FROM {{ source('servicenow_prd','incident') }}
),

renamed AS (
  SELECT
    sys_id::VARCHAR                AS sys_id,
    rfc_value::VARCHAR             AS rfc_value,
    reopened_time::TIMESTAMP       AS reopened_time,
    severity::NUMBER               AS severity,
    caller_id_value::VARCHAR       AS caller_id_value,
    sys_updated_by::VARCHAR        AS sys_updated_by,
    sys_created_on::TIMESTAMP      AS sys_created_on,
    sys_domain_path::VARCHAR       AS sys_domain_path,
    short_description::VARCHAR     AS short_description,
    sys_class_name::VARCHAR        AS sys_class_name,
    sla_due::TIMESTAMP             AS sla_due,
    sys_created_by::VARCHAR        AS sys_created_by,
    state::VARCHAR                 AS state,
    assignment_group::VARCHAR      AS assignment_group,
    contact_type::VARCHAR          AS contact_type,
    incident_state::VARCHAR        AS incident_state,
    sys_updated_on::TIMESTAMP      AS sys_updated_on,
    impact::NUMBER                 AS impact,
    active::BOOLEAN                AS active,
    priority::NUMBER               AS priority,
    opened_at::TIMESTAMP           AS opened_at,
    close_code::VARCHAR            AS close_code,
    resolved_by::VARCHAR           AS resolved_by,
    resolved_at::TIMESTAMP         AS resolved_at,
    reassignment_count::NUMBER     AS reassignment_count,
    close_notes::VARCHAR           AS close_notes,
    assigned_to::VARCHAR           AS assigned_to,
    _fivetran_synced::TIMESTAMP    AS _fivetran_synced
  FROM source
)

SELECT *
FROM renamed