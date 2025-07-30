{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('cornerstone','goal') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    id::NUMBER                                AS goal_id,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    user_id::NUMBER                           AS goal_user_id,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at,
    description::VARCHAR                      AS goal_description,
    visible_to_others::BOOLEAN                AS is_visible_to_others,
    perspective_id::NUMBER                    AS goal_perspective_id,
    created_by_name::VARCHAR                  AS goal_created_by_name,
    title::VARCHAR                            AS goal_title,
    difficulty_to_achieve::NUMBER             AS goal_difficulty_to_achieve,
    status_id::NUMBER                         AS goal_status_id,
    deleted_flag::BOOLEAN                     AS is_deleted,
    num_attachment::NUMBER                    AS goal_attachment_count,
    start_date::TIMESTAMP                     AS goal_start_date,
    aligned_with::VARCHAR                     AS goal_aligned_with,
    target_date::TIMESTAMP                    AS goal_target_date,
    weight::FLOAT                             AS goal_weight,
    progress::FLOAT                           AS goal_progress,
    created_date::TIMESTAMP                   AS goal_created_date,
    created_by_id::VARCHAR                    AS goal_created_by_id,
    difficulty_to_achieve_title::VARCHAR      AS goal_difficulty_to_achieve_title
  FROM source
)

SELECT * FROM renamed