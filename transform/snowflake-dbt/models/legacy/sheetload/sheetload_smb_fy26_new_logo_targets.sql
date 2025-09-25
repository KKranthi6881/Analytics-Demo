WITH source AS (

    SELECT *
    FROM {{ ref('sheetload_smb_fy26_new_logo_targets_source') }}

)

SELECT *
FROM source