WITH source AS (

    SELECT
        lead_id,
        score_date,
        score,
        decile,
        score_group,
        insights,
        run_id,
        model_version,
        sub_model,
        uploaded_at::TIMESTAMP as uploaded_at
    FROM {{ source('data_science', 'ptpl_scores') }}
)

SELECT *
FROM source