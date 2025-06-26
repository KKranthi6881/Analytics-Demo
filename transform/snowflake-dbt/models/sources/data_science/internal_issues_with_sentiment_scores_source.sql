WITH source AS (

    SELECT
        issue_id::NUMBER as issue_id,
        sentiment as sentiment,
        sentiment_score as sentiment_score,
        sentiment_summary as sentiment_summary,
        score_date as score_date,
        model_version as model_version,
        uploaded_at::TIMESTAMP as uploaded_at
    FROM {{ source('data_science', 'internal_issues_with_sentiment_scores') }}

)

SELECT *
FROM source