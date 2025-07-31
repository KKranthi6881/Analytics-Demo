{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'stats_delivery_advertiser') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY _fivetran_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    _fivetran_id::VARCHAR                     AS fivetran_id,
    campaign_custom_fields::VARCHAR           AS stats_campaign_custom_fields,
    advertiser_id::NUMBER                     AS advertiser_id,
    date::DATE                                AS stats_date,
    sconv_click::NUMBER                       AS stats_sconv_click,
    uniq_conv::NUMBER                         AS stats_uniq_conv,
    conv_click::NUMBER                        AS stats_conv_click,
    unique_imp::NUMBER                        AS stats_unique_imp,
    ecpv::NUMBER                              AS stats_ecpv,
    revenue::NUMBER                           AS stats_revenue,
    conv_imp_time_avg::FLOAT                  AS stats_conv_imp_time_avg,
    measure_ias::NUMBER                       AS stats_measure_ias,
    page_start::NUMBER                        AS stats_page_start,
    conv::NUMBER                              AS stats_conv,
    ctr::FLOAT                                AS stats_ctr,
    ecpa::FLOAT                               AS stats_ecpa,
    atos_units::FLOAT                         AS stats_atos_units,
    sub_advertiser::VARCHAR                   AS stats_sub_advertiser,
    s_conv::NUMBER                            AS stats_s_conv,
    vcomp_0::NUMBER                           AS stats_vcomp_0,
    page_time_15_s::NUMBER                    AS stats_page_time_15_s,
    vcomp_75::NUMBER                          AS stats_vcomp_75,
    conv_ip::NUMBER                           AS stats_conv_ip,
    click::NUMBER                             AS stats_click,
    page_time_units::NUMBER                   AS stats_page_time_units,
    tp_cpm_cost::NUMBER                       AS stats_tp_cpm_cost,
    sconv_imp::NUMBER                         AS stats_sconv_imp,
    ecpm::FLOAT                               AS stats_ecpm,
    uniq_ecpa::FLOAT                          AS stats_uniq_ecpa,
    view_percent::FLOAT                       AS stats_view_percent,
    ecpe::FLOAT                               AS stats_ecpe,
    ecpc::FLOAT                               AS stats_ecpc,
    ecpcl::NUMBER                             AS stats_ecpcl,
    vcomp_25::NUMBER                          AS stats_vcomp_25,
    conv_click_time_avg::FLOAT                AS stats_conv_click_time_avg,
    imp::NUMBER                               AS stats_imp,
    conv_rev::NUMBER                          AS stats_conv_rev,
    rcpc::NUMBER                              AS stats_rcpc,
    page_time::NUMBER                         AS stats_page_time,
    rcpe::NUMBER                              AS stats_rcpe,
    vcomp_rate::NUMBER                        AS stats_vcomp_rate,
    rcpa::NUMBER                              AS stats_rcpa,
    rcpm::NUMBER                              AS stats_rcpm,
    profit::NUMBER                            AS stats_profit,
    cvr::FLOAT                                AS stats_cvr,
    conv_imp_derived::NUMBER                  AS stats_conv_imp_derived,
    cost::FLOAT                               AS stats_cost,
    vcomp_50::NUMBER                          AS stats_vcomp_50,
    conv_cookie::NUMBER                       AS stats_conv_cookie,
    vcomp_95::NUMBER                          AS stats_vcomp_95,
    ltr::NUMBER                               AS stats_ltr,
    engage_rate::FLOAT                        AS stats_engage_rate,
    unique_imp_inverse_rate::FLOAT            AS stats_unique_imp_inverse_rate,
    tp_cpc_cost::NUMBER                       AS stats_tp_cpc_cost,
    stats_50_v_2_s_ias::NUMBER                AS stats_stats_50_v_2_s_ias,
    atos::FLOAT                               AS stats_atos,
    rcpcl::NUMBER                             AS stats_rcpcl,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed