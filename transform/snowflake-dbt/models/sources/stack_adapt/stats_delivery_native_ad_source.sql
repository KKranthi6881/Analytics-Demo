WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'stats_delivery_native_ad') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY _fivetran_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    _fivetran_id::VARCHAR                     AS fivetran_id,
    campaign_custom_fields::VARIANT           AS campaign_custom_fields,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    advertiser_id::NUMBER                     AS advertiser_id,
    native_ad_id::NUMBER                      AS native_ad_id,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at,
    date::DATE                                AS stats_date,
    uniq_conv::NUMBER                         AS uniq_conv,
    conv_click::NUMBER                        AS conv_click,
    unique_imp::NUMBER                        AS unique_imp,
    ecpv::NUMBER                              AS ecpv,
    nativead::VARCHAR                         AS nativead,
    conv_imp_time_avg::FLOAT                  AS conv_imp_time_avg,
    measure_ias::NUMBER                       AS measure_ias,
    conv::NUMBER                              AS conv,
    ctr::FLOAT                                AS ctr,
    ecpa::FLOAT                               AS ecpa,
    atos_units::FLOAT                         AS atos_units,
    s_conv::NUMBER                            AS s_conv,
    vcomp_0::NUMBER                           AS vcomp_0,
    page_time_15_s::NUMBER                    AS page_time_15_s,
    vcomp_75::NUMBER                          AS vcomp_75,
    conv_ip::NUMBER                           AS conv_ip,
    click::NUMBER                             AS click,
    page_time_units::NUMBER                   AS page_time_units,
    tp_cpm_cost::NUMBER                       AS tp_cpm_cost,
    sconv_imp::NUMBER                         AS sconv_imp,
    ecpm::FLOAT                               AS ecpm,
    view_percent::FLOAT                       AS view_percent,
    ecpe::FLOAT                               AS ecpe,
    ecpc::FLOAT                               AS ecpc,
    ecpcl::NUMBER                             AS ecpcl,
    vcomp_25::NUMBER                          AS vcomp_25,
    conv_click_time_avg::FLOAT                AS conv_click_time_avg,
    imp::NUMBER                               AS imp,
    conv_rev::NUMBER                          AS conv_rev,
    page_time::NUMBER                         AS page_time,
    rcpe::NUMBER                              AS rcpe,
    vcomp_rate::NUMBER                        AS vcomp_rate,
    profit::NUMBER                            AS profit,
    cvr::FLOAT                                AS cvr,
    conv_imp_derived::NUMBER                  AS conv_imp_derived,
    cost::FLOAT                               AS cost,
    vcomp_50::NUMBER                          AS vcomp_50,
    conv_cookie::NUMBER                       AS conv_cookie,
    vcomp_95::NUMBER                          AS vcomp_95,
    ltr::NUMBER                               AS ltr,
    unique_imp_inverse_rate::FLOAT            AS unique_imp_inverse_rate,
    tp_cpc_cost::NUMBER                       AS tp_cpc_cost_2,
    stats_50_v_2_s_ias::NUMBER                AS stats_50_v_2_s_ias,
    atos::FLOAT                               AS atos,
    rcpcl::NUMBER                             AS rcpcl,
    rcpc::FLOAT                               AS rcpc,
    revenue::FLOAT                            AS revenue,
    rcpa::FLOAT                               AS rcpa,
    rcpm::FLOAT                               AS rcpm
  FROM source
)

SELECT * FROM renamed