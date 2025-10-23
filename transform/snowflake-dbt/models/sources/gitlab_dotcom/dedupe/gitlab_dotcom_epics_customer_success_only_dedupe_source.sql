WITH source AS (
  SELECT *
  FROM {{ source('gitlab_customer_success', 'gitlab_success_epics') }}
),

renamed AS (
  SELECT
    id::NUMBER                               AS id,
    group_id::NUMBER                         AS group_id,
    parent_id::NUMBER                        AS parent_id,
    title::VARCHAR                           AS title,
    description::VARCHAR                     AS description,
    due_date::DATE                           AS due_date,
    created_at::TIMESTAMP_NTZ                AS created_at,
    updated_at::TIMESTAMP_NTZ                AS updated_at,
    state::VARCHAR                           AS state,
    use_case::VARCHAR                        AS use_case,
    sp_objective::VARCHAR                    AS sp_objective,
    status::VARCHAR                          AS status,
    verifiable_outcome::VARCHAR              AS verifiable_outcome,
    web_url::VARCHAR:AS                      AS web_url,
    _uploaded_at::FLOAT                      AS uploaded_at,
    _uploaded_at < MAX(_uploaded_at) OVER () AS is_deleted
  FROM source
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY id
    ORDER BY _uploaded_at DESC
  ) = 1
)

SELECT *
FROM renamed
