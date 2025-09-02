WITH source AS (	

    SELECT *	
    FROM {{ source('sheetload', 'csat_open_text_themes_upload') }}	

), renamed AS (	

    SELECT 	
        gsid::VARCHAR                 AS gsid, 
        comment_themes::VARCHAR       AS comment_themes
    FROM source	

)	
SELECT *	
FROM renamed	