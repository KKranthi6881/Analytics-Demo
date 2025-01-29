WITH dim_date AS (

  SELECT * FROM {{ ref('dim_date') }}

),

accounts_with_opps_boq AS (

  SELECT DISTINCT 
    CONCAT(snap.dim_crm_account_id, snap.close_fiscal_quarter_name) AS concatenation
  FROM {{ ref('mart_crm_opportunity_daily_snapshot') }} AS snap
  LEFT JOIN dim_date
    ON snap.snapshot_date = dim_date.date_actual
  WHERE 
    dim_date.day_of_fiscal_quarter_normalised = 4
    AND snapshot_fiscal_quarter_date = close_fiscal_quarter_date
    AND snap.is_open = TRUE
    AND snap.is_edu_oss = FALSE
    AND snap.is_jihu_account = FALSE
    AND LOWER(snap.order_type_grouped) LIKE ANY ('%growth%', '%new%')
    AND snap.is_stage_1_plus = TRUE
    AND snap.forecast_category_name != 'Omitted'

),

all_booked_accounts AS (

  SELECT
    close_fiscal_quarter_name,
    dim_crm_opportunity_id,
    dim_crm_account_id,
    net_arr                                                                       AS bookings,
    CONCAT(opportunity.dim_crm_account_id, opportunity.close_fiscal_quarter_name) AS concatenation
  FROM {{ ref('mart_crm_opportunity') }} AS opportunity
  LEFT JOIN dim_date
    ON opportunity.close_date = dim_date.date_actual
  WHERE fpa_master_bookings_flag = TRUE

), 

final AS (

  SELECT
    all_accs.dim_crm_opportunity_id,
    all_accs.dim_crm_account_id,
    all_accs.close_fiscal_quarter_name,
    CASE
      WHEN all_accs.concatenation IN (
        SELECT DISTINCT concatenation FROM accounts_with_opps_boq
      )
        THEN 'Starting'
      ELSE 'C&C'
    END AS bucket,
    all_accs.bookings
  FROM all_booked_accounts AS all_accs
  LEFT JOIN accounts_with_opps_boq AS starting
    ON all_accs.concatenation = starting.concatenation

)

SELECT * FROM final