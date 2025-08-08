{{ config(materialized='view') }}

WITH source AS (
  SELECT *
  FROM {{ source('stack_adapt', 'insight_campaign_geo') }}
  WHERE _fivetran_deleted = FALSE
  QUALIFY ROW_NUMBER() OVER (PARTITION BY _fivetran_id ORDER BY _fivetran_synced DESC) = 1
),

renamed AS (
  SELECT
    _fivetran_id::VARCHAR                     AS fivetran_id,
    campaign_custom_fields::VARCHAR           AS insight_campaign_custom_fields,
    campaign_id::NUMBER                       AS campaign_id,
    country::VARCHAR                          AS insight_country,
    conv_click::NUMBER                        AS insight_conv_click,
    acomp_25::NUMBER                          AS insight_acomp_25,
    line_item::VARCHAR                        AS insight_line_item,
    conv_imp_time_avg::FLOAT                  AS insight_conv_imp_time_avg,
    page_start::NUMBER                        AS insight_page_start,
    conv::NUMBER                              AS insight_conv,
    ctr::FLOAT                                AS insight_ctr,
    ecpa::FLOAT                               AS insight_ecpa,
    sub_advertiser::VARCHAR                   AS insight_sub_advertiser,
    s_conv::NUMBER                            AS insight_s_conv,
    vcomp_0::NUMBER                           AS insight_vcomp_0,
    page_time_15_s::NUMBER                    AS insight_page_time_15_s,
    vcomp_75::NUMBER                          AS insight_vcomp_75,
    conv_ip::NUMBER                           AS insight_conv_ip,
    time_on_site::FLOAT                       AS insight_time_on_site,
    acomp_95::NUMBER                          AS insight_acomp_95,
    acomp_50::NUMBER                          AS insight_acomp_50,
    ecpm::FLOAT                               AS insight_ecpm,
    campaign::VARCHAR                         AS insight_campaign,
    view_percent::FLOAT                       AS insight_view_percent,
    region::VARCHAR                           AS insight_region,
    ecpe::FLOAT                               AS insight_ecpe,
    ecpc::FLOAT                               AS insight_ecpc,
    end_date::DATE                            AS insight_end_date,
    vcomp_25::NUMBER                          AS insight_vcomp_25,
    imp::NUMBER                               AS insight_imp,
    conv_rev::FLOAT                           AS insight_conv_rev,
    page_time::FLOAT                          AS insight_page_time,
    acomp_0::NUMBER                           AS insight_acomp_0,
    cvr::FLOAT                                AS insight_cvr,
    start_date::DATE                          AS insight_start_date,
    conv_imp_derived::NUMBER                  AS insight_conv_imp_derived,
    cost::FLOAT                               AS insight_cost,
    vcomp_50::NUMBER                          AS insight_vcomp_50,
    conv_cookie::NUMBER                       AS insight_conv_cookie,
    vcomp_95::NUMBER                          AS insight_vcomp_95,
    engage_rate::FLOAT                        AS insight_engage_rate,
    acomp_75::NUMBER                          AS insight_acomp_75,
    atos::FLOAT                               AS insight_atos,
    _fivetran_deleted::BOOLEAN                AS is_fivetran_deleted,
    _fivetran_synced::TIMESTAMP               AS fivetran_synced_at
  FROM source
)

SELECT * FROM renamed