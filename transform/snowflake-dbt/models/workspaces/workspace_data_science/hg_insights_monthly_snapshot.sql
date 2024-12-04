{{
        config(
          materialized='incremental',
          unique_key='hg_snapshot_id',
          tags=["mnpi_exception"]
        )
    }}
    

/* grain: one row per hg_insights id per month */
WITH snapshot_dates AS (

    SELECT *
    FROM {{ ref('dim_date') }}
    WHERE first_day_of_month >= '2024-12-01'
    AND date_actual = first_day_of_month
    AND date_actual <= CURRENT_DATE {% if is_incremental() %}

    -- this filter will only be applied on an incremental run
    AND date_actual > (SELECT max(snapshot_month) FROM {{ this }})

    {% endif %}

), hg_insights AS (

    SELECT *
    FROM "RAW".salesforce_v2_stitch.HG_Insights__HGTechnographic__c

), hg_insights_spined AS (

    SELECT
      snapshot_dates.date_id     AS snapshot_id,
      snapshot_dates.first_day_of_month AS snapshot_month,
      hg_insights.*
    FROM hg_insights
    INNER JOIN snapshot_dates
    ON snapshot_dates.date_actual >= '1900-01-01'

), final AS (

     SELECT
       {{ dbt_utils.generate_surrogate_key(['snapshot_id', 'id']) }} AS hg_snapshot_id,
       *
     FROM hg_insights_spined

)


SELECT *
FROM final