WITH source AS (

    SELECT *
    FROM {{ source('sixsense','sixsense_media_mid') }}

),

renamed AS (

    SELECT
        sixsense_mid::VARCHAR                   AS sixsense_mid,
        sixsense_account_name::VARCHAR          AS sixsense_account_name,
        sixsense_account_country::VARCHAR       AS sixsense_account_country,
        sixsense_account_domain::VARCHAR        AS sixsense_account_domain,
        sixsense_campaign_name::VARCHAR         AS sixsense_campaign_name,
        sixsense_campaign_id::VARCHAR           AS sixsense_campaign_id,
        ad_group::VARCHAR                       AS ad_group,
        ad_name::VARCHAR                        AS ad_name,
        ad_id::VARCHAR                          AS ad_id,
        impressions::NUMBER                     AS impressions,
        clicks::NUMBER                          AS clicks,
        newly_engaged::NUMBER                   AS newly_engaged,
        increased_engagement::NUMBER            AS increased_engagement,
        spend::NUMBER(18,4)                     AS spend,
        date_day::DATE                          AS date_day,
        _fivetran_synced::TIMESTAMP             AS _fivetran_synced

    FROM source

)

SELECT *
FROM renamed