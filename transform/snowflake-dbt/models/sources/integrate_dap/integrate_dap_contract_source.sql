WITH source AS (

    SELECT *
    FROM {{ source('integrate_dap', 'contract') }}

), renamed AS (

    SELECT
        id::VARCHAR                         AS id,
        campaign_id::VARCHAR                AS campaign_id,
        campaign_name::VARCHAR              AS campaign_name,
        campaign_type::VARCHAR              AS campaign_type,
        publisher_id::VARCHAR               AS publisher_id,
        publisher_name::VARCHAR             AS publisher_name,
        publisher_short_name::VARCHAR       AS publisher_short_name,
        buyer_id::VARCHAR                   AS buyer_id,
        buyer_name::VARCHAR                 AS buyer_name,
        buyer_short_name::VARCHAR           AS buyer_short_name,
        owner_id::VARCHAR                   AS owner_id,
        name::VARCHAR                       AS name,
        alias::VARCHAR                      AS alias,
        status::VARCHAR                     AS status,
        start_date::TIMESTAMP_TZ            AS start_date,
        end_date::TIMESTAMP_TZ              AS end_date,
        created::TIMESTAMP_TZ               AS created,
        modified::TIMESTAMP_TZ              AS modified,
        version::NUMBER                     AS version,
        allocated::NUMBER                   AS allocated,
        percent_to_goal::FLOAT              AS percent_to_goal,
        percent_to_end_date::FLOAT          AS percent_to_end_date,
        channel_name::VARCHAR               AS channel_name,
        time_zone::VARCHAR                  AS time_zone,
        purchase_order::VARCHAR             AS purchase_order,
        insertion_order::VARCHAR            AS insertion_order,
        integration_type::VARCHAR           AS integration_type,
        market_place_type::VARCHAR          AS market_place_type,
        tags::VARCHAR                       AS tags,
        tag_name::VARCHAR                   AS tag_name,
        short_id::VARCHAR                   AS short_id,
        asset_count::NUMBER                 AS asset_count,
        field_count::NUMBER                 AS field_count,
        rejected::NUMBER                    AS rejected,
        proofs_required::BOOLEAN            AS proofs_required,
        agreements_required::BOOLEAN        AS agreements_required,
        agreements_accepted::BOOLEAN        AS agreements_accepted,
        changes_require_approval::BOOLEAN   AS changes_require_approval,
        is_lead_review::BOOLEAN             AS is_lead_review,
        lead_review_type::VARCHAR           AS lead_review_type,
        latest_lead_activity::TIMESTAMP_TZ  AS latest_lead_activity,
        _fivetran_synced::TIMESTAMP_TZ      AS _fivetran_synced,
        _fivetran_deleted::BOOLEAN          AS _fivetran_deleted
    FROM source

)

SELECT *
FROM renamed
WHERE _fivetran_deleted = FALSE
