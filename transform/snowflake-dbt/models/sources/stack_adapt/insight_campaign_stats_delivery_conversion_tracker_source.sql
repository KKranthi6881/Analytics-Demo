WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'insight_campaign_stats_delivery_conversion_tracker') }}

), renamed AS (

    SELECT
      _fivetran_id          AS fivetran_id,
      campaign_custom_fields AS campaign_custom_fields,
      conversion_tracker_id AS conversion_tracker_id,
      date                  AS date,
      uniq_conv             AS uniq_conv,
      conv_click            AS conv_click,
      ecpv                  AS ecpv,
      revenue               AS revenue,
      conv_imp_time_avg     AS conv_imp_time_avg,
      conv                  AS conv,
      ctr                   AS ctr,
      ecpa                  AS ecpa,
      atos_units            AS atos_units,
      s_conv                AS s_conv,
      click                 AS click,
      page_time_units       AS page_time_units,
      tp_cpm_cost           AS tp_cpm_cost,
      ecpm                  AS ecpm,
      ecpe                  AS ecpe,
      ecpc                  AS ecpc,
      ecpcl                 AS ecpcl,
      conv_click_time_avg   AS conv_click_time_avg,
      imp                   AS imp,
      rcpc                  AS rcpc,
      page_time             AS page_time,
      rcpe                  AS rcpe,
      rcpa                  AS rcpa,
      rcpm                  AS rcpm,
      profit                AS profit,
      tracker_conv          AS tracker_conv,
      cvr                   AS cvr,
      conv_imp_derived      AS conv_imp_derived,
      cost                  AS cost,
      conv_cookie           AS conv_cookie,
      ltr                   AS ltr,
      tp_cpc_cost           AS tp_cpc_cost,
      atos                  AS atos,
      rcpcl                 AS rcpcl,
      _fivetran_deleted     AS fivetran_deleted,
      _fivetran_synced      AS fivetran_synced
    FROM source
    WHERE _fivetran_deleted = FALSE
    QUALIFY ROW_NUMBER() OVER (PARTITION BY _fivetran_id ORDER BY _fivetran_synced DESC) = 1

)

SELECT *
FROM renamed
