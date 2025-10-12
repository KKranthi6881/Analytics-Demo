WITH source_data AS (
    SELECT
        -- Parse JSON data from jsontext column
        PARSE_JSON(jsontext)                                            AS json_data,
        uploaded_at
    FROM {{ source('stack_adapt_api', 'conversion_tracker_stats') }}
),

parsed_data AS (
    SELECT DISTINCT
        -- Primary key
        json_value.value['id']::INTEGER                                 AS id,
        
        -- Date dimension
        json_value.value['date']::DATE                                  AS date,
        
        -- Conversion tracker information
        json_value.value['tracker_conv']::VARCHAR                       AS conversion_tracker_name,
        
        -- Core metrics
        json_value.value['atos']::DECIMAL(18,4)                         AS attributed_time_on_site,
        json_value.value['atos_units']::INTEGER                         AS attributed_time_on_site_units,
        json_value.value['click']::INTEGER                              AS clicks,
        json_value.value['click_cvr']::DECIMAL(10,6)                    AS click_conversion_rate,
        json_value.value['conv']::INTEGER                               AS conversions,
        json_value.value['conv_click']::INTEGER                         AS conversions_from_clicks,
        json_value.value['conv_click_time_avg']::DECIMAL(18,4)          AS average_click_to_conversion_time,
        json_value.value['conv_cookie']::INTEGER                        AS cookie_conversions,
        json_value.value['conv_imp_derived']::INTEGER                   AS impression_derived_conversions,
        json_value.value['conv_imp_time_avg']::DECIMAL(18,4)            AS average_impression_to_conversion_time,
        json_value.value['cost']::DECIMAL(18,4)                         AS cost,
        json_value.value['ctr']::DECIMAL(10,6)                          AS click_through_rate,
        json_value.value['cvr']::DECIMAL(10,6)                          AS conversion_rate,
        
        -- Performance metrics
        json_value.value['ecpa']::DECIMAL(18,4)                         AS effective_cost_per_acquisition,
        json_value.value['ecpc']::DECIMAL(18,4)                         AS effective_cost_per_click,
        json_value.value['ecpcl']::DECIMAL(18,4)                        AS effective_cost_per_click_landing,
        json_value.value['ecpe']::DECIMAL(18,4)                         AS effective_cost_per_engagement,
        json_value.value['ecpm']::DECIMAL(18,4)                         AS effective_cost_per_mille,
        json_value.value['ecpv']::DECIMAL(18,4)                         AS effective_cost_per_view,
        
        -- Impressions and engagement
        json_value.value['imp']::INTEGER                                AS impressions,
        json_value.value['imp_cvr']::DECIMAL(10,6)                      AS impression_conversion_rate,
        json_value.value['ltr']::DECIMAL(10,6)                          AS landing_page_rate,
        
        -- Page metrics
        json_value.value['page_time']::DECIMAL(18,4)                    AS page_time,
        json_value.value['page_time_units']::INTEGER                    AS page_time_units,
        
        -- Revenue and profit
        json_value.value['profit']::DECIMAL(18,4)                       AS profit,
        json_value.value['revenue']::DECIMAL(18,4)                      AS revenue,
        
        -- Return metrics
        json_value.value['rcpa']::DECIMAL(18,4)                         AS return_cost_per_acquisition,
        json_value.value['rcpc']::DECIMAL(18,4)                         AS return_cost_per_click,
        json_value.value['rcpcl']::DECIMAL(18,4)                        AS return_cost_per_click_landing,
        json_value.value['rcpe']::DECIMAL(18,4)                         AS return_cost_per_engagement,
        json_value.value['rcpm']::DECIMAL(18,4)                         AS return_cost_per_mille,
        json_value.value['rcpv']::DECIMAL(18,4)                         AS return_cost_per_view,
        
        -- Additional conversion metrics
        json_value.value['s_conv']::INTEGER                             AS server_conversions,
        json_value.value['tp_cpc_cost']::DECIMAL(18,4)                  AS third_party_cpc_cost,
        json_value.value['tp_cpm_cost']::DECIMAL(18,4)                  AS third_party_cpm_cost,
        json_value.value['uniq_conv']::INTEGER                          AS unique_conversions,
        
        -- Metadata
        MAX(uploaded_at)                                                AS uploaded_at
    FROM source_data,
         LATERAL FLATTEN(INPUT => PARSE_JSON(json_data), OUTER => TRUE) json_value
    {{ dbt_utils.group_by(n=39) }}
)

SELECT * FROM parsed_data