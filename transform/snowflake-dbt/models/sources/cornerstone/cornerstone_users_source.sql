{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('cornerstone','users') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    id::NUMBER                                AS user_id,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at,
    mgr_name_last::VARCHAR                    AS manager_last_name,
    is_user_absent::BOOLEAN                   AS is_user_absent,
    ref::VARCHAR                              AS user_reference,
    appr_id::NUMBER                           AS approver_id,
    status_id::NUMBER                         AS user_status_id,
    i_mgr_id::NUMBER                          AS indirect_manager_id,
    mgr_email::VARCHAR                        AS manager_email,
    create_date::TIMESTAMP                    AS user_created_date,
    appr_name_first::VARCHAR                  AS approver_first_name,
    indirect_manager_ref::NUMBER              AS indirect_manager_reference,
    i_mgr_name_last::VARCHAR                  AS indirect_manager_last_name,
    last_login::TIMESTAMP                     AS user_last_login_at,
    indirect_manager_name::VARCHAR            AS indirect_manager_name,
    hire_date_orig::TIMESTAMP                 AS user_original_hire_date,
    guid::VARCHAR                             AS user_guid,
    last_touched_date_utc::TIMESTAMP          AS user_last_touched_at,
    mgr_name_first::VARCHAR                   AS manager_first_name,
    mgr_id::NUMBER                            AS manager_id,
    appr_name_last::VARCHAR                   AS approver_last_name,
    allow_reconcile::BOOLEAN                  AS is_reconcile_allowed,
    login::VARCHAR                            AS user_login,
    name_last::VARCHAR                        AS user_last_name,
    has_photo::BOOLEAN                        AS has_photo,
    name_first::VARCHAR                       AS user_first_name,
    approval::NUMBER                          AS user_approval_level,
    i_mgr_name_first::VARCHAR                 AS indirect_manager_first_name,
    hire_date_last::TIMESTAMP                 AS user_last_hire_date,
    i_mgr_email::VARCHAR                      AS indirect_manager_email,
    applicant_archived_flag::BOOLEAN          AS is_applicant_archived,
    modify_date::TIMESTAMP                    AS user_modified_at,
    category_id::NUMBER                       AS user_category_id,
    employment_status_id::NUMBER              AS user_employment_status_id,
    mgr_ref::VARCHAR                          AS manager_reference
  FROM source
)

SELECT * FROM renamed