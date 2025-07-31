WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'creative') }}

), renamed AS (

    SELECT
      id                    AS creative_id,
      api_frameworks        AS api_frameworks,
      cta_text              AS cta_text,
      status_description    AS status_description,
      status_code           AS status_code,
      input_tagline         AS input_tagline,
      input_heading         AS input_heading,
      channel               AS channel,
      created_at            AS created_at,
      audit_status          AS audit_status,
      brandname             AS brandname,
      updated_at            AS updated_at,
      name                  AS creative_name,
      input_landing_url     AS input_landing_url,
      state                 AS state,
      click_url             AS click_url,
      _fivetran_deleted     AS fivetran_deleted,
      _fivetran_synced      AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed