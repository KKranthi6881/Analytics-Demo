WITH source AS (

   SELECT

        installation_id::VARCHAR               as installation_id,
        host_name::VARCHAR                     as host_name,
        dim_crm_account_id::VARCHAR            as dim_crm_account_id,
        match_quality::VARCHAR                 as match_quality,
        score_date::TIMESTAMP_NTZ              as score_date,
        score::NUMBER(38,4)                    as score,
        decile::NUMBER(38,0)                   as decile,
        score_group::NUMBER(38,0)              as score_group,
        insights::VARCHAR                      as insights,
        run_id::VARCHAR                        as run_id,
        model_version::VARCHAR(50)             as model_version,
        sub_model::VARCHAR                     as sub_model,
        uploaded_at::TIMESTAMP_NTZ             as uploaded_at,

   FROM {{ source('data_science', 'ptpf_self_managed_scores') }}
)

SELECT *
FROM source
