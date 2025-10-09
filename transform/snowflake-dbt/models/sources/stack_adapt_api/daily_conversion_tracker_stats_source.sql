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
        VALUE:id::INTEGER                                   AS id,
        
        -- Date dimension
        VALUE:date::DATE                                    AS date,
        
        -- Conversion tracker information
        VALUE:tracker_conv::VARCHAR                         AS conversion_tracker_name,
        
        -- Core metrics
        VALUE:atos::DECIMAL(18,4)                          AS attributed_time_on_site,
        VALUE:atos_units::INTEGER                          AS attributed_time_on_site_units,
        VALUE:click::INTEGER                               AS clicks,
        VALUE:click_cvr::DECIMAL(10,6)                     AS click_conversion_rate,
        VALUE:conv::INTEGER                                AS conversions,
        VALUE:conv_click::INTEGER                          AS conversions_from_clicks,
        VALUE:conv_click_time_avg::DECIMAL(18,4)           AS average_click_to_conversion_time,
        VALUE:conv_cookie::INTEGER                         AS cookie_conversions,
        VALUE:conv_imp_derived::INTEGER                    AS impression_derived_conversions,
        VALUE:conv_imp_time_avg::DECIMAL(18,4)             AS average_impression_to_conversion_time,
        VALUE:cost::DECIMAL(18,4)                          AS cost,
        VALUE:ctr::DECIMAL(10,6)                           AS click_through_rate,
        VALUE:cvr::DECIMAL(10,6)                           AS conversion_rate,
        
        -- Performance metrics
        VALUE:ecpa::DECIMAL(18,4)                          AS effective_cost_per_acquisition,
        VALUE:ecpc::DECIMAL(18,4)                          AS effective_cost_per_click,
        VALUE:ecpcl::DECIMAL(18,4)                         AS effective_cost_per_click_landing,
        VALUE:ecpe::DECIMAL(18,4)                          AS effective_cost_per_engagement,
        VALUE:ecpm::DECIMAL(18,4)                          AS effective_cost_per_mille,
        VALUE:ecpv::DECIMAL(18,4)                          AS effective_cost_per_view,
        
        -- Impressions and engagement
        VALUE:imp::INTEGER                                 AS impressions,
        VALUE:imp_cvr::DECIMAL(10,6)                       AS impression_conversion_rate,
        VALUE:ltr::DECIMAL(10,6)                           AS landing_page_rate,
        
        -- Page metrics
        VALUE:page_time::DECIMAL(18,4)                     AS page_time,
        VALUE:page_time_units::INTEGER                     AS page_time_units,
        
        -- Revenue and profit
        VALUE:profit::DECIMAL(18,4)                        AS profit,
        VALUE:revenue::DECIMAL(18,4)                       AS revenue,
        
        -- Return metrics
        VALUE:rcpa::DECIMAL(18,4)                          AS return_cost_per_acquisition,
        VALUE:rcpc::DECIMAL(18,4)                          AS return_cost_per_click,
        VALUE:rcpcl::DECIMAL(18,4)                         AS return_cost_per_click_landing,
        VALUE:rcpe::DECIMAL(18,4)                          AS return_cost_per_engagement,
        VALUE:rcpm::DECIMAL(18,4)                          AS return_cost_per_mille,
        VALUE:rcpv::DECIMAL(18,4)                          AS return_cost_per_view,
        
        -- Additional conversion metrics
        VALUE:s_conv::INTEGER                              AS server_conversions,
        VALUE:tp_cpc_cost::DECIMAL(18,4)                   AS third_party_cpc_cost,
        VALUE:tp_cpm_cost::DECIMAL(18,4)                   AS third_party_cpm_cost,
        VALUE:uniq_conv::INTEGER                           AS unique_conversions,
        
        -- Metadata
        uploaded_at,
        CURRENT_TIMESTAMP()                                AS _loaded_at
        
    FROM source_data
    INNER JOIN LATERAL FLATTEN(INPUT => json_data)

),

final AS (
    SELECT 
        *,
        
        -- Calculated fields
        CASE 
            WHEN impressions > 0 THEN (clicks::DECIMAL(18,4) / impressions::DECIMAL(18,4)) * 100 
            ELSE 0 
        END                                                    AS calculated_click_through_rate,
        
        CASE 
            WHEN clicks > 0 THEN (conversions::DECIMAL(18,4) / clicks::DECIMAL(18,4)) * 100 
            ELSE 0 
        END                                                    AS calculated_conversion_rate,
        
        CASE 
            WHEN conversions > 0 THEN cost::DECIMAL(18,4) / conversions::DECIMAL(18,4) 
            ELSE 0 
        END                                                    AS calculated_cost_per_acquisition,
        
        CASE 
            WHEN clicks > 0 THEN cost::DECIMAL(18,4) / clicks::DECIMAL(18,4) 
            ELSE 0 
        END                                                    AS calculated_cost_per_click,
        
        CASE 
            WHEN impressions > 0 THEN (cost::DECIMAL(18,4) / impressions::DECIMAL(18,4)) * 1000 
            ELSE 0 
        END                                                    AS calculated_cost_per_mille,
        
        -- ROI calculation
        CASE 
            WHEN cost > 0 THEN ((revenue::DECIMAL(18,4) - cost::DECIMAL(18,4)) / cost::DECIMAL(18,4)) * 100 
            ELSE 0 
        END                                                    AS return_on_investment_percentage
        
    FROM parsed_data
)

SELECT * FROM final