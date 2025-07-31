{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'creative') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    id::NUMBER                                AS creative_id,
    api_frameworks::VARCHAR                   AS creative_api_frameworks,
    cta_text::VARCHAR                         AS creative_cta_text,
    status_description::VARCHAR               AS creative_status_description,
    status_code::NUMBER                       AS creative_status_code,
    input_tagline::VARCHAR                    AS creative_input_tagline,
    input_heading::VARCHAR                    AS creative_input_heading,
    channel::VARCHAR                          AS creative_channel,
    created_at::TIMESTAMP                     AS creative_created_at,
    audit_status::VARCHAR                     AS creative_audit_status,
    brandname::VARCHAR                        AS creative_brandname,
    updated_at::TIMESTAMP                     AS creative_updated_at,
    name::VARCHAR                             AS creative_name,
    input_landing_url::VARCHAR                AS creative_input_landing_url,
    state::VARCHAR                            AS creative_state,
    click_url::VARCHAR                        AS creative_click_url,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed