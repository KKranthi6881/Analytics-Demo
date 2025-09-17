WITH source AS (

    SELECT *
    FROM {{ ref('sheetload_ae_targets_source') }}

)

SELECT *
FROM source