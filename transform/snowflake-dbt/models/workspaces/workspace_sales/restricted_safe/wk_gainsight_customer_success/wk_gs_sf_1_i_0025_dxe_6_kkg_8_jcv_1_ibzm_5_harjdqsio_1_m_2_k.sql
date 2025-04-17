{{ config(
    tags=["mnpi","gainsight"]
) }}

WITH source AS (

    SELECT *
    FROM {{ ref('sf_1_i_0025_dxe_6_kkg_8_jcv_1_ibzm_5_harjdqsio_1_m_2_k') }}

)

SELECT *
FROM source