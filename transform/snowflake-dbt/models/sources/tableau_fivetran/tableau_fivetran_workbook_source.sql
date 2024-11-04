WITH source AS (
  SELECT *
  FROM {{ source('tableau_fivetran','workbook') }}
),

renamed AS (
  SELECT
  -- @pemp these original table's columns are uppercase. Do I need to call these in uppercase?
    id::VARCHAR                             AS id,
    _fivetran_deleted::BOOLEAN              AS _fivetran_deleted,
    owner_id::VARCHAR                       AS owner_id,
    project_id::VARCHAR                     AS project_id,
    --_fivetran_synced::VARCHAR             AS _fivetran_synced, @pemp do you recommend deleting or leaving this? Is this being used in the sources.yml?
    show_tab::BOOLEAN                       AS show_tab,
    encrypt_extract::BOOLEAN                AS encrypt_extract,
    created_at::TIMESTAMP                   AS created_at,
    webpage_url::VARCHAR                    AS webpage_url,
    description::VARCHAR                    AS description,
    location_id::VARCHAR                    AS location_id,
    location_type::VARCHAR                  AS location_type,
    location_name::VARCHAR                  AS location_name,
    updated_at::TIMESTAMP                   AS updated_at,
    size::NUMBER                            AS size,
    default_view_id::VARCHAR                AS default_view_id,
    name::VARCHAR                           AS name,
    content_url::VARCHAR                    AS content_url
    site_luid::VARCHAR                      AS site_luid,
  FROM source
)

SELECT *, EXLUDE(_fivetran_deleted)
FROM renamed
WHERE NOT _fivetran_deleted