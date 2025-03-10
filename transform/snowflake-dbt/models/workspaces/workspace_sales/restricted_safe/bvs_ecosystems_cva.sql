{{ config({
        "materialized": "table",
        "transient": false
    })
}}

WITH base AS (

  SELECT *
  FROM {{ ref('ecosystems_cva') }}

)

  SELECT *
  FROM base