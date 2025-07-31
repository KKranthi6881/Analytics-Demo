{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'stats_delivery_conversion_tracker') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY _fivetran_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    _fivetran_id::VARCHAR                     AS fivetran_id,
    campaign_custom_fields::VARCHAR           AS stats_campaign_custom_fields,
    conversion_tracker_id::NUMBER             AS conversion_tracker_id,
    date::DATE                                AS stats_date,
    uniq_conv::NUMBER                         AS stats_uniq_conv,
    conv_click::NUMBER                        AS stats_conv_click,
    ecpv::NUMBER                              AS stats_ecpv,
    revenue::NUMBER                           AS stats_revenue,
    conv_imp_time_avg::FLOAT                  AS stats_conv_imp_time_avg,
    conv::NUMBER                              AS stats_conv,
    ctr::NUMBER                               AS stats_ctr,
    ecpa::NUMBER                              AS stats_ecpa,
    atos_units::NUMBER                        AS stats_atos_units,
    s_conv::NUMBER                            AS stats_s_conv,
    click::NUMBER                             AS stats_click,
    page_time_units::NUMBER                   AS stats_page_time_units,
    tp_cpm_cost::NUMBER                       AS stats_tp_cpm_cost,
    ecpm::NUMBER                              AS stats_ecpm,
    ecpe::NUMBER                              AS stats_ecpe,
    ecpc::NUMBER                              AS stats_ecpc,
    ecpcl::NUMBER                             AS stats_ecpcl,
    conv_click_time_avg::FLOAT                AS stats_conv_click_time_avg,
    imp::NUMBER                               AS stats_imp,
    rcpc::NUMBER                              AS stats_rcpc,
    page_time::NUMBER                         AS stats_page_time,
    rcpe::NUMBER                              AS stats_rcpe,
    rcpa::NUMBER                              AS stats_rcpa,
    rcpm::NUMBER                              AS stats_rcpm,
    profit::NUMBER                            AS stats_profit,
    tracker_conv::VARCHAR                     AS stats_tracker_conv,
    cvr::NUMBER                               AS stats_cvr,
    conv_imp_derived::NUMBER                  AS stats_conv_imp_derived,
    cost::NUMBER                              AS stats_cost,
    conv_cookie::NUMBER                       AS stats_conv_cookie,
    ltr::NUMBER                               AS stats_ltr,
    tp_cpc_cost::NUMBER                       AS stats_tp_cpc_cost,
    atos::NUMBER                              AS stats_atos,
    rcpcl::NUMBER                             AS stats_rcpcl,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed