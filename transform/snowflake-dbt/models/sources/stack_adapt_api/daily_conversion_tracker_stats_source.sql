WITH source_data AS (
  SELECT
    -- Parse JSON data from jsontext column
    PARSE_JSON(jsontext) AS json_data,
    uploaded_at
  FROM {{ source('stackadapt_api', 'conversion_tracker_stats') }}
), 

parsed_data AS (
  SELECT
    -- Primary key
    json_value['id']::INTEGER AS id,
    
    -- Date dimension
    json_value['date']::DATE AS date,
    
    -- Conversion tracker information
    json_value['tracker_conv']::VARCHAR AS conversion_tracker_name,
    
    -- Core metrics
    json_value['atos']::DECIMAL(18,4) AS attributed_time_on_site,
    json_value['atos_units']::INTEGER AS attributed_time_on_site_units,
    json_value['click']::INTEGER AS clicks,
    json_value['click_cvr']::DECIMAL(10,6) AS click_conversion_rate,
    json_value['conv']::INTEGER AS conversions,
    json_value['conv_click']::INTEGER AS conversions_from_clicks,
    json_value['conv_click_time_avg']::DECIMAL(18,4) AS average_click_to_conversion_time,
    json_value['conv_cookie']::INTEGER AS cookie_conversions,
    json_value['conv_imp_derived']::INTEGER AS impression_derived_conversions,
    json_value['conv_imp_time_avg']::DECIMAL(18,4) AS average_impression_to_conversion_time,
    json_value['cost']::DECIMAL(18,4) AS cost,
    json_value['ctr']::DECIMAL(10,6) AS click_through_rate,
    json_value['cvr']::DECIMAL(10,6) AS conversion_rate,
    
    -- Performance metrics
    json_value['ecpa']::DECIMAL(18,4) AS effective_cost_per_acquisition,
    json_value['ecpc']::DECIMAL(18,4) AS effective_cost_per_click,
    json_value['ecpcl']::DECIMAL(18,4) AS effective_cost_per_click_landing,
    json_value['ecpe']::DECIMAL(18,4) AS effective_cost_per_engagement,
    json_value['ecpm']::DECIMAL(18,4) AS effective_cost_per_mille,
    json_value['ecpv']::DECIMAL(18,4) AS effective_cost_per_view,
    
    -- Impressions and engagement
    json_value['imp']::INTEGER AS impressions,
    json_value['imp_cvr']::DECIMAL(10,6) AS impression_conversion_rate,
    json_value['ltr']::DECIMAL(10,6) AS landing_page_rate,
    
    -- Page metrics
    json_value['page_time']::DECIMAL(18,4) AS page_time,
    json_value['page_time_units']::INTEGER AS page_time_units,
    
    -- Revenue and profit
    json_value['profit']::DECIMAL(18,4) AS profit,
    json_value['revenue']::DECIMAL(18,4) AS revenue,
    
    -- Return metrics
    json_value['rcpa']::DECIMAL(18,4) AS return_cost_per_acquisition,
    json_value['rcpc']::DECIMAL(18,4) AS return_cost_per_click,
    json_value['rcpcl']::DECIMAL(18,4) AS return_cost_per_click_landing,
    json_value['rcpe']::DECIMAL(18,4) AS return_cost_per_engagement,
    json_value['rcpm']::DECIMAL(18,4) AS return_cost_per_mille,
    json_value['rcpv']::DECIMAL(18,4) AS return_cost_per_view,
    
    -- Additional conversion metrics
    json_value['s_conv']::INTEGER AS server_conversions,
    json_value['tp_cpc_cost']::DECIMAL(18,4) AS third_party_cpc_cost,
    json_value['tp_cpm_cost']::DECIMAL(18,4) AS third_party_cpm_cost,
    json_value['uniq_conv']::INTEGER AS unique_conversions,
    
    -- Metadata
    uploaded_at,
    CURRENT_TIMESTAMP() AS _loaded_at
  FROM source_data
  INNER JOIN LATERAL FLATTEN(INPUT => json_data) AS json_value
)

SELECT * FROM parsed_data