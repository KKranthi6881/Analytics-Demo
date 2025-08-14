WITH source AS (	

    SELECT *	
    FROM {{ source('sheetload', 'all_usat_survey_summary') }}	

), renamed AS (	

    SELECT 	
        usat_qtr::VARCHAR                                      AS usat_qtr, 
        crm_customer_id::VARCHAR                               AS crm_customer_id,	
        customer_name::VARCHAR                                 AS customer_name,	
        gitlab_product_plan::VARCHAR                           AS gitlab_product_plan,	
        dot_com_or_sm::VARCHAR                                 AS dot_com_or_sm,
        csat_response::VARCHAR                                 AS csat_response,
        open_response_why_satisfied::VARCHAR                   AS open_response_why_satisfied,	
        open_response_how_we_improve::VARCHAR                  AS open_response_how_we_improve,
        product_area::VARCHAR                                  AS product_area,	
        primary_gitlab_section_connected_to_feedback::VARCHAR  AS primary_gitlab_section_connected_to_feedback,
        theme_1::VARCHAR                                       AS theme_1,
        theme_2::VARCHAR                                       AS theme_2
    FROM source	

)	
SELECT *	
FROM renamed	