{{ config({
        "materialized": "incremental",
        "unique_key": "mart_arr_snapshot_id",
        "tags": ["edm_snapshot", "arr_snapshots"]
    })
}}

/* grain: one record per subscription, product per month */
WITH snapshot_dates AS (

    SELECT *
    FROM {{ ref('dim_date') }}
    WHERE date_actual >= '2020-03-01'
    AND date_actual <= CURRENT_DATE {% if is_incremental() %}

    -- this filter will only be applied on an incremental run
    AND date_id > (SELECT max(snapshot_id) FROM {{ this }})

    {% endif %}

), mart_arr AS (

    SELECT *
    FROM {{ ref('prep_mart_arr_snapshot_base') }}

), mart_arr_spined AS (

    SELECT
      snapshot_dates.date_id     AS snapshot_id,
      snapshot_dates.date_actual AS snapshot_date,
      mart_arr.*
    FROM mart_arr
    INNER JOIN snapshot_dates
    ON snapshot_dates.date_actual >= mart_arr.dbt_valid_from
    AND snapshot_dates.date_actual < {{ coalesce_to_infinity('mart_arr.dbt_valid_to') }}

), parent_arr AS (

    SELECT
      arr_month,
      dim_parent_crm_account_id,
      SUM(arr)                                   AS arr
    FROM mart_arr_spined
    {{ dbt_utils.group_by(n=2) }}

), parent_arr_band_calc AS (

    SELECT
      arr_month,
      dim_parent_crm_account_id,
      COALESCE(customer_band_level_1,CASE
        WHEN arr > 5000 THEN 'ARR > $5K'
        WHEN arr <= 5000 THEN 'ARR <= $5K'
      END)                                       AS customer_band_level_1,
      COALESCE(customer_band_level_2,CASE
        WHEN arr <=5000 THEN '<=$5k'
        WHEN arr >5000 and arr <=100000 THEN '$5k-$100K'
        WHEN arr >100000 and arr <=1000000 THEN '$100K-$1M'
        ELSE '>$1M'
      END)                                       AS customer_band_level_2
    FROM parent_arr

), final AS (

     SELECT
       {{ dbt_utils.generate_surrogate_key(['snapshot_id', 'primary_key']) }} AS mart_arr_snapshot_id,
       mart_arr_spined.*,
       customer_band_level_1,
       customer_band_level_2
     FROM mart_arr_spined
     FROM mart_arr_spined
      LEFT JOIN parent_arr_band_calc
      ON cohort_diffs.arr_month = parent_arr_band_calc.arr_month
      AND cohort_diffs.dim_parent_crm_account_id = parent_arr_band_calc.dim_parent_crm_account_id

)


SELECT *
FROM final
