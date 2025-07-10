WITH source AS (

    SELECT
        run_id                    as run_id,
        model_name                as model_name,
        sub_model                 as sub_model,
        model_version             as model_version,
        scoring_date              as scoring_date,
        feature_name              as feature_name,
        psi_value                 as psi_value,
        feature_importance        as feature_importance,
        status                    as status,
        created_at::TIMESTAMP     as created_at
        
    FROM {{ source('data_science', 'model_feature_drift') }}
)

SELECT *
FROM source