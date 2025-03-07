WITH source AS (
  SELECT *
  FROM {{ source('servicenow_prd','sys_user_group') }}
),

renamed AS (
  SELECT
    sys_id::VARCHAR              AS sys_id,
    name::VARCHAR                AS name,
    description::VARCHAR         AS description,
    manager::VARCHAR             AS manager,
    parent::VARCHAR              AS parent,
    active::BOOLEAN              AS active,
    type::VARCHAR                AS type,
    sys_created_on::TIMESTAMP    AS sys_created_on,
    sys_updated_on::TIMESTAMP    AS sys_updated_on,
    sys_created_by::VARCHAR      AS sys_created_by,
    sys_updated_by::VARCHAR      AS sys_updated_by,
    sys_domain::VARCHAR          AS sys_domain,
    include_members::BOOLEAN     AS include_members,
    roles::VARCHAR               AS roles,
    email::VARCHAR               AS email,
    default_assignee::VARCHAR    AS default_assignee,
    source::VARCHAR              AS source,
    exclude_manager::BOOLEAN     AS exclude_manager,
    cost_center::VARCHAR         AS cost_center,
    _fivetran_synced::TIMESTAMP  AS _fivetran_synced
  FROM source
)

SELECT *
FROM renamed