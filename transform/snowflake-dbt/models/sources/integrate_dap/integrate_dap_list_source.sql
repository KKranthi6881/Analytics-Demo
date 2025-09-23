WITH source AS (

    SELECT *
    FROM {{ source('integrate_dap', 'list') }}

), renamed AS (

    SELECT
        id::VARCHAR                      AS id,
        name::VARCHAR                    AS name,
        type::VARCHAR                    AS type,
        source::VARCHAR                  AS source,
        owner_id::VARCHAR                AS owner_id,
        entry::NUMBER                    AS entry,
        mapping_count::NUMBER            AS mapping_count,
        created_at::TIMESTAMP_NTZ        AS created_at,
        last_modified::TIMESTAMP_NTZ     AS last_modified,
        case_sensitive::BOOLEAN          AS case_sensitive,
        is_md_5::BOOLEAN                 AS is_md_5,
        is_locked::BOOLEAN               AS is_locked,
        _fivetran_synced::TIMESTAMP_TZ   AS _fivetran_synced,
        _fivetran_deleted::BOOLEAN       AS _fivetran_deleted
    FROM source

)

SELECT *
FROM renamed
WHERE _fivetran_deleted = FALSE
