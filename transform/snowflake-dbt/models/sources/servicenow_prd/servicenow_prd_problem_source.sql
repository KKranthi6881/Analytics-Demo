WITH source AS (
  SELECT *
  FROM {{ source('servicenow_prd','problem') }}
),

renamed AS (
  SELECT
    sys_id::VARCHAR                 AS sys_id,
    number::VARCHAR                 AS number,
    short_description::VARCHAR      AS short_description,
    description::VARCHAR            AS description,
    state::VARCHAR                  AS state,
    priority::NUMBER                AS priority,
    impact::NUMBER                  AS impact,
    assigned_to::VARCHAR            AS assigned_to,
    assignment_group::VARCHAR       AS assignment_group,
    sys_created_on::TIMESTAMP       AS sys_created_on,
    sys_updated_on::TIMESTAMP       AS sys_updated_on,
    sys_created_by::VARCHAR         AS sys_created_by,
    sys_updated_by::VARCHAR         AS sys_updated_by,
    opened_at::TIMESTAMP            AS opened_at,
    closed_at::TIMESTAMP            AS closed_at,
    resolved_at::TIMESTAMP          AS resolved_at,
    resolved_by::VARCHAR            AS resolved_by,
    known_error::BOOLEAN            AS known_error,
    workaround::VARCHAR             AS workaround,
    review_date::DATE               AS review_date,
    root_cause::VARCHAR             AS root_cause,
    fix_notes::VARCHAR              AS fix_notes,
    category::VARCHAR               AS category,
    subcategory::VARCHAR            AS subcategory,
    active::BOOLEAN                 AS active,
    related_incidents::VARCHAR      AS related_incidents,
    assigned_to_value::VARCHAR      AS assigned_to_value,
    assignment_group_value::VARCHAR AS assignment_group_value,
    _fivetran_synced::TIMESTAMP     AS _fivetran_synced
  FROM source
)

SELECT *
FROM renamed