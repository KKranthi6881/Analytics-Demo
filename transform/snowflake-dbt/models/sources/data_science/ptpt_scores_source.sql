WITH source AS (

    SELECT
        namespace_id            as namespace_id,
        score_date              as score_date,
        score                   as score,
        decile                  as decile,
        importance              as importance,
        grouping                as score_group,
        insights                as insights,
        run_id                  as run_id,
        model_version           as model_version,
        sub_model               as sub_model,
        uploaded_at::TIMESTAMP  as uploaded_at
    FROM {{ source('data_science', 'ptpt_scores') }}
)

SELECT *
FROM source