WITH source AS (

  SELECT * 
  FROM {{ source('driveload', 'stack_adapt_conversion_data') }}

), renamed AS (

    SELECT
      "Advertiser_ID"::NUMBER                     AS advertiser_id,
      "Advertiser"::VARCHAR                       AS advertiser,
      "Campaign_Group_ID"::NUMBER                 AS campaign_group_id,
      "Campaign_Group"::VARCHAR                   AS campaign_group,
      "Campaign_ID"::NUMBER                       AS campaign_id,
      "Campaign"::VARCHAR                         AS campaign,
      "Date"::DATE                                AS date,
      "Conversion_Trackers"::VARCHAR              AS conversion_trackers,
      "Channel_Type"::VARCHAR                     AS channel_type,
      "Channel_Subtype"::VARCHAR                  AS channel_subtype,
      "Conversions"::NUMBER                       AS conversions,
      "_UPDATED_AT"::FLOAT                        AS updated_at
    FROM source

)

SELECT * 
FROM renamed