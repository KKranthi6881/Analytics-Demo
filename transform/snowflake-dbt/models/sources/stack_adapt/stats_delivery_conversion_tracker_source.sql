WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'stats_delivery_conversion_tracker') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY _fivetran_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    _fivetran_id::VARCHAR                     AS fivetran_id,
    campaign_custom_fields::VARIANT           AS campaign_custom_fields,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    conversion_tracker_id::NUMBER             AS conversion_tracker_id,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at,
    date::DATE                                AS stats_date,
    uniq_conv::NUMBER                         AS uniq_conv,
    conv_click::NUMBER                        AS conv_click,
    ecpv::NUMBER                              AS ecpv,
    revenue::NUMBER                           AS revenue,
    conv_imp_time_avg::FLOAT                  AS conv_imp_time_avg,
    conv::NUMBER                              AS conv,
    ctr::NUMBER                               AS ctr,
    ecpa::NUMBER                              AS ecpa,
    atos_units::NUMBER                        AS atos_units,
    s_conv::NUMBER                            AS s_conv,
    click::NUMBER                             AS click,
    page_time_units::NUMBER                   AS page_time_units,
    tp_cpm_cost::NUMBER                       AS tp_cpm_cost,
    ecpm::NUMBER                              AS ecpm,
    ecpe::NUMBER                              AS ecpe,
    ecpc::NUMBER                              AS ecpc,
    ecpcl::NUMBER                             AS ecpcl,
    conv_click_time_avg::FLOAT                AS conv_click_time_avg,
    imp::NUMBER                               AS imp,
    rcpc::NUMBER                              AS rcpc,
    page_time::NUMBER                         AS page_time,
    rcpe::NUMBER                              AS rcpe,
    rcpm::NUMBER                              AS rcpm,
    profit::NUMBER                            AS profit,
    tracker_conv::VARCHAR                     AS tracker_conv,
    cvr::NUMBER                               AS cvr,
    conv_imp_derived::NUMBER                  AS conv_imp_derived,
    cost::NUMBER                              AS cost,
    conv_cookie::NUMBER                       AS conv_cookie,
    ltr::NUMBER                               AS ltr,
    tp_cpc_cost::NUMBER                       AS tp_cpc_cost_2,
    atos::NUMBER                              AS atos,
    rcpcl::NUMBER                             AS rcpcl,
    rcpa::NUMBER                              AS rcpa
  FROM source
)

SELECT * FROM renamed