WITH source AS (

    SELECT *
    FROM {{ ref('sheetload_team_health_data_source') }}

)

SELECT *
FROM source