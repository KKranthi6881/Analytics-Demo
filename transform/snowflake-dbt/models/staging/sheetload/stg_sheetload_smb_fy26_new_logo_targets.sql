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
      sales_qualified_source_name,
      quarterly_target_smb
    FROM source

)

SELECT *
FROM final