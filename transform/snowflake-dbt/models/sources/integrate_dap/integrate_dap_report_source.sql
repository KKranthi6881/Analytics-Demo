WITH source AS (

    SELECT *
    FROM {{ source('integrate_dap', 'report') }}

), renamed AS (

    SELECT
        id::VARCHAR                         AS id,
        name::VARCHAR                       AS name,
        type::VARCHAR                       AS type,
        created_by::VARCHAR                 AS created_by,
        created_at::TIMESTAMP_TZ            AS created_at,
        modified_at::TIMESTAMP_TZ           AS modified_at,
        template::VARCHAR                   AS template,
        file_name::VARCHAR                  AS file_name,
        file_type::VARCHAR                  AS file_type,
        upcoming_run_time::TIMESTAMP_TZ     AS upcoming_run_time,
        include_current_and_future::BOOLEAN AS include_current_and_future,
        single_file::BOOLEAN                AS single_file,
        allow_extended_access::BOOLEAN      AS allow_extended_access,
        auto_add_sources_type::VARIANT      AS auto_add_sources_type,
        schedule::VARIANT                   AS schedule,
        _fivetran_synced::TIMESTAMP_TZ      AS _fivetran_synced,
        _fivetran_deleted::BOOLEAN          AS _fivetran_deleted
    FROM source

)

SELECT *
FROM renamed
WHERE _fivetran_deleted = FALSE
