WITH source AS (

    SELECT *
    FROM {{ source('stack_adapt', 'insight_campaign_stats_delivery_campaign_group') }}

), renamed AS (

    SELECT
      _fivetran_id          AS fivetran_id,
      campaign_custom_fields AS campaign_custom_fields,
      advertiser_id         AS advertiser_id,
      line_item_id          AS line_item_id,
      date                  AS date,
      sconv_click           AS sconv_click,
      uniq_conv             AS uniq_conv,
      conv_click            AS conv_click,
      unique_imp            AS unique_imp,
      ecpv                  AS ecpv,
      revenue               AS revenue,
      line_item             AS line_item,
      conv_imp_time_avg     AS conv_imp_time_avg,
      measure_ias           AS measure_ias,
      page_start            AS page_start,
      conv                  AS conv,
      ctr                   AS ctr,
      ecpa                  AS ecpa,
      atos_units            AS atos_units,
      s_conv                AS s_conv,
      vcomp_0               AS vcomp_0,
      page_time_15_s        AS page_time_15_s,
      vcomp_75              AS vcomp_75,
      conv_ip               AS conv_ip,
      click                 AS click,
      page_time_units       AS page_time_units,
      tp_cpm_cost           AS tp_cpm_cost,
      sconv_imp             AS sconv_imp,
      ecpm                  AS ecpm,
      uniq_ecpa             AS uniq_ecpa,
      view_percent          AS view_percent,
      ecpe                  AS ecpe,
      ecpc                  AS ecpc,
      ecpcl                 AS ecpcl,
      vcomp_25              AS vcomp_25,
      conv_click_time_avg   AS conv_click_time_avg,
      imp                   AS imp,
      conv_rev              AS conv_rev,
      rcpc                  AS rcpc,
      page_time             AS page_time,
      rcpe                  AS rcpe,
      vcomp_rate            AS vcomp_rate,
      rcpa                  AS rcpa,
      rcpm                  AS rcpm,
      profit                AS profit,
      cvr                   AS cvr,
      conv_imp_derived      AS conv_imp_derived,
      cost                  AS cost,
      vcomp_50              AS vcomp_50,
      conv_cookie           AS conv_cookie,
      vcomp_95              AS vcomp_95,
      ltr                   AS ltr,
      engage_rate           AS engage_rate,
      unique_imp_inverse_rate AS unique_imp_inverse_rate,
      tp_cpc_cost           AS tp_cpc_cost,
      stats_50_v_2_s_ias    AS stats_50_v_2_s_ias,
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
