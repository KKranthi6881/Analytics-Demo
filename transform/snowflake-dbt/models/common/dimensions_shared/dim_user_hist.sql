{{ config({
        "materialized": "table",
        "unique_key": "dim_user_snapshot_hist_id",
        "tags": ["edm_snapshot"]
    })
}}

WITH dim_user_snapshot AS (

    SELECT
      {{ dbt_utils.generate_surrogate_key(['dbt_updated_at', 'dim_user_sk']) }} AS dim_user_snapshot_hist_id,
	  *
    FROM {{ ref('dim_user_snapshot') }}

)

SELECT 
  *
FROM
  dim_user_snapshot  
