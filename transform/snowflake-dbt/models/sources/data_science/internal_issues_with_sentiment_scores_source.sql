WITH source AS (

    SELECT
        issue_id::NUMBER,
        sentiment,
        sentiment_score,
        sentiment_summary,
        score_date,
        model_version,
        uploaded_at::TIMESTAMP as uploaded_at
    FROM {{ source('data_science', 'internal_issues_with_sentiment_scores') }}

)

SELECT *
FROM source