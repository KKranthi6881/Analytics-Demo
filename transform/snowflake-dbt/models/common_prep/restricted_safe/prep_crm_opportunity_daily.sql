{{
  config(
    tags=['six_hourly'],
    materialized="incremental",
    unique_key="crm_opportunity_snapshot_id",
    on_schema_change="sync_all_columns"
  )
}}

WITH source AS (

  SELECT *
  FROM {{ ref('prep_crm_opportunity_live') }}  

),

daily_spine AS (

  SELECT *
  FROM {{ ref('dim_date') }}
  /* Restricting snapshot model to only have data from this date forward. 
     More information https://gitlab.com/gitlab-data/analytics/-/issues/14418#note_1134521216
  */
  WHERE date_actual::DATE >= '2020-02-01' 
    AND date_actual <= CURRENT_DATE
     {% if is_incremental() %}
      -- Add a lookback window to keep the is_latest_snapshot flag up to date
      AND date_actual > DATEADD(DAY, -1, (SELECT MAX(snapshot_date) FROM {{ this }}))
    {% endif %}

),

combined AS (

  SELECT
    {{ dbt_utils.generate_surrogate_key(['source.dim_crm_opportunity_id','daily_spine.date_id'])}}   AS crm_opportunity_snapshot_id,
    daily_spine.date_id                                                                              AS snapshot_date_id,
    daily_spine.date_actual                                                                          AS snapshot_date,
    ROW_NUMBER() OVER (
      PARTITION BY dim_crm_opportunity_id
      ORDER BY snapshot_date DESC
    ) AS row_number,
    source.*
  FROM source
  INNER JOIN daily_spine
    ON source.dbt_valid_from::DATE <= daily_spine.date_actual
      AND (source.dbt_valid_to::DATE > daily_spine.date_actual OR source.dbt_valid_to IS NULL)

), 

final AS (

  SELECT 
    combined.*, 
    CASE 
      -- Remove deleted opportunities from "live" data 
      WHEN row_number = 1 AND NOT is_deleted 
        THEN TRUE
          ELSE FALSE
    END AS is_latest_snapshot
  FROM combined

)

SELECT *
FROM final