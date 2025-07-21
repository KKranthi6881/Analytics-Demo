{{ config(
    tags=["mnpi_exception"],
    )
}}

WITH source AS (

  SELECT *
  FROM {{ ref('model_mart_ptpf_sm_plus_pu_descriptions') }}

)

SELECT
    * EXCLUDE updated_at,
    SYSDATE() as updated_at
FROM source