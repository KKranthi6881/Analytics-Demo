WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'insight_campaign_geo') }}

), renamed AS (

    SELECT
      _fivetran_id          AS fivetran_id,
      campaign_custom_fields AS campaign_custom_fields,
      campaign_id           AS campaign_id,
      country               AS country,
      conv_click            AS conv_click,
      acomp_25              AS acomp_25,
      line_item             AS line_item,
      conv_imp_time_avg     AS conv_imp_time_avg,
      page_start            AS page_start,
      conv                  AS conv,
      ctr                   AS ctr,
      ecpa                  AS ecpa,
      sub_advertiser        AS sub_advertiser,
      s_conv                AS s_conv,
      vcomp_0               AS vcomp_0,
      page_time_15_s        AS page_time_15_s,
      vcomp_75              AS vcomp_75,
      conv_ip               AS conv_ip,
      time_on_site          AS time_on_site,
      acomp_95              AS acomp_95,
      acomp_50              AS acomp_50,
      ecpm                  AS ecpm,
      campaign              AS campaign,
      view_percent          AS view_percent,
      region                AS region,
      ecpe                  AS ecpe,
      ecpc                  AS ecpc,
      end_date              AS end_date,
      vcomp_25              AS vcomp_25,
      imp                   AS imp,
      conv_rev              AS conv_rev,
      page_time             AS page_time,
      acomp_0               AS acomp_0,
      cvr                   AS cvr,
      start_date            AS start_date,
      conv_imp_derived      AS conv_imp_derived,
      cost                  AS cost,
      vcomp_50              AS vcomp_50,
      conv_cookie           AS conv_cookie,
      vcomp_95              AS vcomp_95,
      engage_rate           AS engage_rate,
      acomp_75              AS acomp_75,
      atos                  AS atos,
      _fivetran_deleted     AS fivetran_deleted,
      _fivetran_synced      AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY _fivetran_id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed