WITH source AS (

        SELECT * 
        FROM {{ source('sheetload','gitlab_data_driven_attribution_weights') }}

        )
        SELECT * 
        FROM source
