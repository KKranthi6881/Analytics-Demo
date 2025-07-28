{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('cornerstone','goal') 
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
  }}
),

renamed AS (
  SELECT
    id::NUMBER                                AS id,
    _fivetran_deleted::BOOLEAN                AS _fivetran_deleted,
    user_id::NUMBER                           AS user_id,
    _fivetran_synced::TIMESTAMP               AS _fivetran_synced,
    description::VARCHAR                      AS description,
    visible_to_others::BOOLEAN                AS visible_to_others,
    perspective_id::NUMBER                    AS perspective_id,
    created_by_name::VARCHAR                  AS created_by_name,
    title::VARCHAR                            AS title,
    difficulty_to_achieve::NUMBER             AS difficulty_to_achieve,
    status_id::NUMBER                         AS status_id,
    deleted_flag::BOOLEAN                     AS deleted_flag,
    num_attachment::NUMBER                    AS num_attachment,
    start_date::TIMESTAMP                     AS start_date,
    aligned_with::VARCHAR                     AS aligned_with,
    target_date::TIMESTAMP                    AS target_date,
    weight::FLOAT                             AS weight,
    progress::FLOAT                           AS progress,
    created_date::TIMESTAMP                   AS created_date,
    created_by_id::VARCHAR                    AS created_by_id,
    difficulty_to_achieve_title::VARCHAR      AS difficulty_to_achieve_title
  FROM source
)

SELECT * FROM renamed