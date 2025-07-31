WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'campaign') }}

), renamed AS (

    SELECT
      id                       AS campaign_id,
      uk_county_options        AS uk_county_options,
      weekday_percents         AS weekday_percents,
      us_state_options         AS us_state_options,
      custom_segments_ids      AS custom_segments_ids,
      weekday_budgets          AS weekday_budgets,
      supply_type_options      AS supply_type_options,
      country_options          AS country_options,
      canada_province_options  AS canada_province_options,
      category_options         AS category_options,
      device_type_options      AS device_type_options,
      other_state_options      AS other_state_options,
      demo_and_interests_ids   AS demo_and_interests_ids,
      custom_segments_list     AS custom_segments_list,
      domain_options           AS domain_options,
      language_options         AS language_options,
      third_party_segments     AS third_party_segments,
      demo_and_interests_list  AS demo_and_interests_list,
      advertiser_id            AS advertiser_id,
      line_item_id             AS line_item_id,
      optimize_value           AS optimize_value,
      bid_type                 AS bid_type,
      optimize_type            AS optimize_type,
      state                    AS state,
      budget                   AS budget,
      status_description       AS status_description,
      bid_amount_total         AS bid_amount_total,
      name                     AS name,
      freq_cap_time            AS freq_cap_time,
      weekday_enabled          AS weekday_enabled,
      start_date               AS start_date,
      end_date                 AS end_date,
      status_code              AS status_code,
      is_deal_id_strict        AS is_deal_id_strict,
      freq_cap_limit           AS freq_cap_limit,
      domain_action            AS domain_action,
      use_dma                  AS use_dma,
      engagement_tracking_type AS engagement_tracking_type,
      pace_evenly              AS pace_evenly,
      day_part_enabled         AS day_part_enabled,
      _fivetran_deleted        AS fivetran_deleted,
      _fivetran_synced         AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed