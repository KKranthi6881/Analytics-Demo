WITH source AS (

    SELECT *
    FROM {{ source('tableau_fivetran', 'data_source') }}

), renamed AS (

    SELECT
        id::VARCHAR                        AS data_source_id,
        owner_id::VARCHAR                  AS owner_id,
        project_id::VARCHAR                AS project_id,
        show_tab::BOOLEAN                  AS is_show_tab,
        created_at::TIMESTAMP_TZ           AS created_at,
        webpage_url::VARCHAR               AS webpage_url,
        description::VARCHAR               AS data_source_description,
        location_id::VARCHAR               AS location_id,
        location_type::VARCHAR             AS location_type,
        location_name::VARCHAR             AS project_name,
        updated_at::TIMESTAMP_TZ           AS updated_at,
        size::NUMBER                       AS data_source_size,
        default_view_id::VARCHAR           AS default_view_id,
        name::VARCHAR                      AS data_source_name,
        content_url::VARCHAR               AS data_source_content_url

    FROM source
    WHERE NOT _fivetran_deleted

)

SELECT *
FROM renamed