{{ config(
     materialized = "view"
) }}

WITH model_feature_drift AS (

    SELECT

        run_id                                          as run_id,
        model_name                                      as model_name,
        sub_model                                       as sub_model,
        model_version                                   as model_version,
        scoring_date                                    as scoring_date,
        feature_name                                    as feature_name,
        psi_value                                       as psi_value,
        feature_importance                              as feature_importance,
        status                                          as status,
        created_at                                      as created_at

    FROM {{ ref('model_feature_drift_source') }}

)

SELECT *
FROM model_feature_drift