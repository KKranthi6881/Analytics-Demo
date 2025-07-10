WITH source AS (

    SELECT
        run_id                                          as run_id,
        model_name                                      as model_name,
        sub_model                                       as sub_model,
        model_version                                   as model_version,
        scoring_date                                    as scoring_date,
        record_count                                    as record_count,
        prediction_metrics                              as prediction_metrics,
        prediction_baseline                             as prediction_baseline,
        prediction_drift                                as prediction_drift,
        prediction_drift_status                         as prediction_drift_status,
        feature_drift_summary                           as feature_drift_summary,
        feature_drift_status                            as feature_drift_status,
        model_configuration                             as model_configuration,
        created_at::TIMESTAMP                           as created_at
        
    FROM {{ source('data_science', 'model_scoring_summary') }}
)

SELECT *
FROM source