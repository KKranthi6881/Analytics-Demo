WITH zuora_revenue_calendar AS (

    SELECT *
    FROM {{source('zuora_revenue_share','zuora_revenue_share_calendar')}}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY accountingperiodid ORDER BY incrementalrefreshdate DESC) = 1

), renamed AS (

    SELECT
    
      CONCAT(accountingperiodid::VARCHAR,'01')                     AS period_id,
      accountingperiodname::VARCHAR                                AS period_name,
      accountingperiodnumber::VARCHAR                              AS period_number,
      accountingperiodstartdate::DATETIME                          AS calendar_start_date,
      accountingperiodenddate::DATETIME                            AS calendar_end_date,
      accountingyearstartdate::DATETIME                            AS year_start_date,
      accountingquarternumber::VARCHAR                             AS quarter_number,
      accountingquarterstartdate::DATETIME                         AS quarter_start_date,
      accountingperiodyear::VARCHAR                                AS period_year,
      accountingquarterenddate::DATETIME                           AS quarter_end_date,
      accountingyearenddate::DATETIME                              AS year_end_date,
      revenueclientid::VARCHAR                                     AS client_id,
      createdby::VARCHAR                                           AS calendar_created_by,
      createddate::DATETIME                                        AS calendar_created_date,
      updatedby::VARCHAR                                           AS calendar_updated_by,
      updateddate::DATETIME                                        AS calendar_updated_date,
      incrementalrefreshdate::DATETIME                             AS incremental_update_date

    FROM zuora_revenue_calendar

)

SELECT *
FROM renamed