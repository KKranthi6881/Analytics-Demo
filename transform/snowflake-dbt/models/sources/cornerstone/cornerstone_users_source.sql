{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('cornerstone','users')
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
  }}
),

renamed AS (
  SELECT
    id::NUMBER                                AS id,
    _fivetran_deleted::BOOLEAN                AS _fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS _fivetran_synced,
    mgr_name_last::VARCHAR                    AS mgr_name_last,
    is_user_absent::BOOLEAN                   AS is_user_absent,
    ref::VARCHAR                              AS ref,
    appr_id::NUMBER                           AS appr_id,
    status_id::NUMBER                         AS status_id,
    i_mgr_id::NUMBER                          AS i_mgr_id,
    mgr_email::VARCHAR                        AS mgr_email,
    create_date::TIMESTAMP                    AS create_date,
    appr_name_first::VARCHAR                  AS appr_name_first,
    indirect_manager_ref::NUMBER              AS indirect_manager_ref,
    i_mgr_name_last::VARCHAR                  AS i_mgr_name_last,
    last_login::TIMESTAMP                     AS last_login,
    indirect_manager_name::VARCHAR            AS indirect_manager_name,
    hire_date_orig::TIMESTAMP                 AS hire_date_orig,
    guid::VARCHAR                             AS guid,
    last_touched_date_utc::TIMESTAMP          AS last_touched_date_utc,
    mgr_name_first::VARCHAR                   AS mgr_name_first,
    mgr_id::NUMBER                            AS mgr_id,
    appr_name_last::VARCHAR                   AS appr_name_last,
    allow_reconcile::BOOLEAN                  AS allow_reconcile,
    login::VARCHAR                            AS login,
    name_last::VARCHAR                        AS name_last,
    has_photo::BOOLEAN                        AS has_photo,
    name_first::VARCHAR                       AS name_first,
    approval::NUMBER                          AS approval,
    i_mgr_name_first::VARCHAR                 AS i_mgr_name_first,
    hire_date_last::TIMESTAMP                 AS hire_date_last,
    i_mgr_email::VARCHAR                      AS i_mgr_email,
    applicant_archived_flag::BOOLEAN          AS applicant_archived_flag,
    modify_date::TIMESTAMP                    AS modify_date,
    category_id::NUMBER                       AS category_id,
    employment_status_id::NUMBER              AS employment_status_id,
    mgr_ref::VARCHAR                          AS mgr_ref
  FROM source
)

SELECT * FROM renamed