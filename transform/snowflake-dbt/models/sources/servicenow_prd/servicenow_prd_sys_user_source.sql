WITH source AS (
  SELECT *
  FROM {{ source('servicenow_prd','sys_user') }}
),

renamed AS (
  SELECT
    sys_id::VARCHAR              AS sys_id,
    user_name::VARCHAR           AS user_name,
    first_name::VARCHAR          AS first_name,
    last_name::VARCHAR           AS last_name,
    email::VARCHAR               AS email,
    phone::VARCHAR               AS phone,
    mobile_phone::VARCHAR        AS mobile_phone,
    title::VARCHAR               AS title,
    department::VARCHAR          AS department,
    manager::VARCHAR             AS manager,
    location::VARCHAR            AS location,
    company::VARCHAR             AS company,
    active::BOOLEAN              AS active,
    locked_out::BOOLEAN          AS locked_out,
    last_login::TIMESTAMP        AS last_login,
    notification::VARCHAR        AS notification,
    sys_created_on::TIMESTAMP    AS sys_created_on,
    sys_updated_on::TIMESTAMP    AS sys_updated_on,
    sys_created_by::VARCHAR      AS sys_created_by,
    sys_updated_by::VARCHAR      AS sys_updated_by,
    sys_domain::VARCHAR          AS sys_domain,
    sys_class_name::VARCHAR      AS sys_class_name,
    vip::BOOLEAN                 AS vip,
    time_zone::VARCHAR           AS time_zone,
    language::VARCHAR            AS language,
    user_password::VARCHAR       AS user_password,
    gender::VARCHAR              AS gender,
    street::VARCHAR              AS street,
    city::VARCHAR                AS city,
    state::VARCHAR               AS state,
    country::VARCHAR             AS country,
    zip::VARCHAR                 AS zip,
    _fivetran_synced::TIMESTAMP  AS _fivetran_synced
  FROM source
)

SELECT *
FROM renamed