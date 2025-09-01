WITH source AS (

    SELECT
        crm_account_id,
        score_date,
        cluster_id,
        cluster_name,
        icp_group,
        run_id,
        model_version,
        sub_model,
        uploaded_at::TIMESTAMP as uploaded_at
    FROM {{ source('data_science', 'icp_successful_accounts_scores') }}
)

SELECT *
FROM source