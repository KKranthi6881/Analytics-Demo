WITH source AS (

  SELECT *
  FROM {{ ref('ptpf_sm_plus_pu_descriptions') }}

)

SELECT
    *,
    SYSDATE() as updated_at
FROM source