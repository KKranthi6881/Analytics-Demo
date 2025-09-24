{{ config(
    tags=["mnpi_exception"]
) }}

WITH source AS (

    SELECT *
    FROM {{ ref('sheetload_smb_fy26_new_logo_targets_source') }}

), final AS (

    SELECT
      fiscal_quarter,
      role_level_1,
      geo_split,
      all_smb,
      quarterly_target
    FROM source

)

SELECT *
FROM final