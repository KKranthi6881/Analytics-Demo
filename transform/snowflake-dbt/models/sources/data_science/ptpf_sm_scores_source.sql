WITH source AS (

    SELECT
        installation_id,
        host_name,
        dim_crm_account_id,
        match_quality,
        score_date,
        score,
        decile,
        score_group,
        insights,
        uploaded_at,
        model_version
    FROM {{ source('data_science', 'ptpf_self_managed_scores') }}
)

SELECT *
FROM source
