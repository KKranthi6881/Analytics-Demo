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
    advertiser_id::NUMBER                     AS advertiser_id,
    conv_click::NUMBER                        AS stats_conv_click,
    acomp_25::NUMBER                          AS stats_acomp_25,
    line_item::VARCHAR                        AS stats_line_item,
    conv_imp_time_avg::FLOAT                  AS stats_conv_imp_time_avg,
    page_start::NUMBER                        AS stats_page_start,
    conv::NUMBER                              AS stats_conv,
    ctr::FLOAT                                AS stats_ctr,
    ecpa::FLOAT                               AS stats_ecpa,
    sub_advertiser::VARCHAR                   AS stats_sub_advertiser,
    s_conv::NUMBER                            AS stats_s_conv,
    vcomp_0::NUMBER                           AS stats_vcomp_0,
    page_time_15_s::NUMBER                    AS stats_page_time_15_s,
    vcomp_75::NUMBER                          AS stats_vcomp_75,
    conv_ip::NUMBER                           AS stats_conv_ip,
    time_on_site::FLOAT                       AS stats_time_on_site,
    acomp_95::NUMBER                          AS stats_acomp_95,
    acomp_50::NUMBER                          AS stats_acomp_50,
    ecpm::FLOAT                               AS stats_ecpm,
    advertiser::VARCHAR                       AS stats_advertiser,
    view_percent::FLOAT                       AS stats_view_percent,
    ecpe::FLOAT                               AS stats_ecpe,
    ecpc::FLOAT                               AS stats_ecpc,
    end_date::DATE                            AS stats_end_date,
    vcomp_25::NUMBER                          AS stats_vcomp_25,
    imp::NUMBER                               AS stats_imp,
    conv_rev::FLOAT                           AS stats_conv_rev,
    page_time::FLOAT                          AS stats_page_time,
    acomp_0::NUMBER                           AS stats_acomp_0,
    cvr::FLOAT                                AS stats_cvr,
    start_date::DATE                          AS stats_start_date,
    conv_imp_derived::NUMBER                  AS stats_conv_imp_derived,
    cost::FLOAT                               AS stats_cost,
    vcomp_50::NUMBER                          AS stats_vcomp_50,
    conv_cookie::NUMBER                       AS stats_conv_cookie,
    vcomp_95::NUMBER                          AS stats_vcomp_95,
    engage_rate::FLOAT                        AS stats_engage_rate,
    acomp_75::NUMBER                          AS stats_acomp_75,
    atos::FLOAT                               AS stats_atos,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed