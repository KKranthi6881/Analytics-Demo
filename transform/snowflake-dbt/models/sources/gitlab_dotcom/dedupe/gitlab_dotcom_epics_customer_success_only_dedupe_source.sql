WITH source as (
    SELECT * 
    FROM {{ source('gitlab_customer_success', 'gitlab_success_epics') }}
),

latest_run as (
    select max(_uploaded_at) as max_uploaded_at
    from source
),

renamed as (
    SELECT 
        id::NUMBER                                                                  AS id,
        group_id::NUMBER                                                            AS group_id,
        parent_id::NUMBER                                                           AS parent_id,
        title::VARCHAR                                                              AS title,
        description::VARCHAR                                                        AS description,
        due_date::DATE                                                              AS due_date,
        created_at::TIMESTAMP_NTZ                                                   AS created_at,
        updated_at::TIMESTAMP_NTZ                                                   AS updated_at,
        state::VARCHAR                                                              AS state,
        use_case::VARCHAR                                                           AS use_case,
        sp_objective::VARCHAR                                                       AS sp_objective,
        status::VARCHAR                                                             AS status,
        verifiable_outcome::VARCHAR                                                 AS verifiable_outcome,
        _uploaded_at::TIMESTAMP_NTZ                                                 AS uploaded_at, 
        IFF(uploaded_at < (select max_uploaded_at from latest_run), TRUE, FALSE)    AS is_deleted
    FROM source
    QUALIFY ROW_NUMBER() over (
        PARTITION BY id 
        ORDER BY uploaded_at DESC
    ) = 1
)

select * 
from renamed