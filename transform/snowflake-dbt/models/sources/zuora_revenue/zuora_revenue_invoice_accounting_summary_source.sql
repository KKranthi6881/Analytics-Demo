WITH zuora_revenue_invoice_accounting_summary AS (

    SELECT *
    FROM {{source('zuora_revenue_share','zuora_revenue_invoice_accounting_summary')}}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY revenueperiodid, revenuecontractlineid, rootrevenuecontractlineid, revenuecontractid, accountingtypeid, accountingsegment, scheduletype ORDER BY validuntil DESC) = 1

), renamed AS (

    SELECT
    
      accountingtypeid::VARCHAR                                    AS accounting_type_id,
      accrualflag::VARCHAR                                         AS accrual_flag,
      accountingsegment::VARCHAR                                   AS accounting_segments,
      revenuebookid::VARCHAR                                       AS book_id,
      revenueclientid::VARCHAR                                     AS client_id,
      functionaladdition::VARCHAR                                  AS functional_addition,
      functionaladditionqtd::VARCHAR                               AS functional_addition_qtd,
      functionaladditionutd::VARCHAR                               AS functional_addition_utd,
      functionaladditionytd::VARCHAR                               AS functional_addition_ytd,
      functionalactivity::VARCHAR                                  AS functional_activity,
      functionalactivityqtd::VARCHAR                               AS functional_activity_qtd,
      functionalactivityutd::VARCHAR                               AS functional_activity_utd,
      functionalactivityytd::VARCHAR                               AS functional_activity_ytd,
      functionalbeginbalance::VARCHAR                              AS functional_begin_balance,
      functionalbeginbalanceqtd::VARCHAR                           AS functional_begin_balance_qtd,
      functionalbeginbalanceutd::VARCHAR                           AS functional_begin_balance_utd,
      functionalbeginbalanceytd::VARCHAR                           AS functional_begin_balance_ytd,
      functionalimpairment::VARCHAR                                AS functional_impairment,
      functionalimpairmentqtd::VARCHAR                             AS functional_impairment_qtd,
      functionalimpairmentutd::VARCHAR                             AS functional_impairment_utd,
      functionalimpairmentytd::VARCHAR                             AS functional_impairment_ytd,
      functionalendingbalance::VARCHAR                             AS functional_ending_balance,
      functionalnetting::VARCHAR                                   AS functional_netting,
      functionalnettingreversal::VARCHAR                           AS functional_netting_reversal,
      functionalpostedamount::VARCHAR                              AS functional_posted_amount,
      functionalrelease::VARCHAR                                   AS functional_release,
      functionalreleaseqtd::VARCHAR                                AS functional_release_qtd,
      functionalreleaseutd::VARCHAR                                AS functional_release_utd,
      functionalreleaseytd::VARCHAR                                AS functional_release_ytd,
      functionalunpostedamount::VARCHAR                            AS functional_unposted_amount,
      functionalunbilledaddition::VARCHAR                          AS functional_unbilled_addition,
      functionalunbilledadditionqtd::VARCHAR                       AS functional_unbilled_addition_qtd,
      functionalunbilledadditionytd::VARCHAR                       AS functional_unbilled_addition_ytd,
      revenuecontractlineid::VARCHAR                               AS line_id,
      nettingentryflag::VARCHAR                                    AS netting_entry_flag,
      accountingperiodenddate::DATETIME                            AS period_end_date,
      accountingperiodnumber::VARCHAR                              AS period_number,
      accountingquarterenddate::DATETIME                           AS quarter_end_date,
      accountingquarterstartdate::DATETIME                         AS quarter_start_date,
      accountingperiodstartdate::DATETIME                          AS period_start_date,
      accountingperiodyear::VARCHAR                                AS period_year,
      accountingyearenddate::DATETIME                              AS year_end_date,
      accountingyearstartdate::DATETIME                            AS year_start_date,
      revenueperiodid::VARCHAR                                     AS period_id,
      accountingquarternumber::VARCHAR                             AS quarter_number,
      revenuecontractid::VARCHAR                                   AS revenue_contract_id,
      revenuecontractversion::VARCHAR                              AS revenue_contract_version,
      rootrevenuecontractlineid::VARCHAR                           AS root_line_id,
      reportingaddition::VARCHAR                                   AS reporting_addition,
      reportingadditionqtd::VARCHAR                                AS reporting_addition_qtd,
      reportingadditionutd::VARCHAR                                AS reporting_addition_utd,
      reportingadditionytd::VARCHAR                                AS reporting_addition_ytd,
      reportingactivity::VARCHAR                                   AS reporting_activity,
      reportingactivityqtd::VARCHAR                                AS reporting_activity_qtd,
      reportingactivityutd::VARCHAR                                AS reporting_activity_utd,
      reportingactivityytd::VARCHAR                                AS reporting_activity_ytd,
      reportingbeginbalance::VARCHAR                               AS reporting_begin_balance,
      reportingbeginbalanceqtd::VARCHAR                            AS reporting_begin_balance_qtd,
      reportingbeginbalanceutd::VARCHAR                            AS reporting_begin_balance_utd,
      reportingbeginbalanceytd::VARCHAR                            AS reporting_begin_balance_ytd,
      reportingimpairment::VARCHAR                                 AS reporting_impairment,
      reportingimpairmentqtd::VARCHAR                              AS reporting_impairment_qtd,
      reportingimpairmentutd::VARCHAR                              AS reporting_impairment_utd,
      reportingimpairmentytd::VARCHAR                              AS reporting_impairment_ytd,
      reportingendingbalance::VARCHAR                              AS reporting_ending_balance,
      reportingnetting::VARCHAR                                    AS reporting_netting,
      reportingnettingreversal::VARCHAR                            AS reporting_netting_reversal,
      reportingpostedamount::VARCHAR                               AS reporting_posted_amount,
      reportingrelease::VARCHAR                                    AS reporting_release,
      reportingreleaseqtd::VARCHAR                                 AS reporting_release_qtd,
      reportingreleaseutd::VARCHAR                                 AS reporting_release_utd,
      reportingreleaseytd::VARCHAR                                 AS reporting_release_ytd,
      reportingunpostedamount::VARCHAR                             AS reporting_unposted_amount,
      reportingunbilledaddition::VARCHAR                           AS reporting_unbilled_addition,
      reportingunbilledadditionqtd::VARCHAR                        AS reporting_unbilled_addition_qtd,
      reportingunbilledadditionytd::VARCHAR                        AS reporting_unbilled_addition_ytd,
      scheduletype::VARCHAR                                        AS schedule_type,
      transactionaladdition::VARCHAR                               AS transactional_addition,
      transactionaladditionqtd::VARCHAR                            AS transactional_addition_qtd,
      transactionaladditionutd::VARCHAR                            AS transactional_addition_utd,
      transactionaladditionytd::VARCHAR                            AS transactional_addition_ytd,
      transactionalactivity::VARCHAR                               AS transactional_activity,
      transactionalactivityqtd::VARCHAR                            AS transactional_activity_qtd,
      transactionalactivityutd::VARCHAR                            AS transactional_activity_utd,
      transactionalactivityytd::VARCHAR                            AS transactional_activity_ytd,
      transactionalbeginbalance::VARCHAR                           AS transactional_begin_balance,
      transactionalbeginbalanceqtd::VARCHAR                        AS transactional_begin_balance_qtd,
      transactionalbeginbalanceutd::VARCHAR                        AS transactional_begin_balance_utd,
      transactionalbeginbalanceytd::VARCHAR                        AS transactional_begin_balance_ytd,
      transactionalimpairment::VARCHAR                             AS transactional_impairment,
      transactionalimpairmentqtd::VARCHAR                          AS transactional_impairment_qtd,
      transactionalimpairmentutd::VARCHAR                          AS transactional_impairment_utd,
      transactionalimpairmentytd::VARCHAR                          AS transactional_impairment_ytd,
      transactionalendingbalance::VARCHAR                          AS transactional_ending_balance,
      transactionalnetting::VARCHAR                                AS transactional_netting,
      transactionalnettingreversal::VARCHAR                        AS transactional_netting_reversal,
      transactionalpostedamount::VARCHAR                           AS transactional_posted_amount,
      transactionalrelease::VARCHAR                                AS transactional_release,
      transactionalreleaseqtd::VARCHAR                             AS transactional_release_qtd,
      transactionalreleaseutd::VARCHAR                             AS transactional_release_utd,
      transactionalreleaseytd::VARCHAR                             AS transactional_release_ytd,
      transactionalunpostedamount::VARCHAR                         AS transactional_unposted_amount,
      transactionalunbilledaddition::VARCHAR                       AS transactional_unbilled_addition,
      transactionalunbilledadditionqtd::VARCHAR                    AS transactional_unbilled_addition_qtd,
      transactionalunbilledadditionytd::VARCHAR                    AS transactional_unbilled_addition_ytd,
      validfrom::DATETIME                                          AS valid_from,
      validuntil::DATETIME                                         AS valid_until

      -- Note: The following columns from the original source are not available in the new target:
      -- CRTD_BY, CRTD_DT, UPDT_BY, UPDT_DT, INCR_UPDT_DT, SEC_ATR_VAL
      -- F_RT_AR, F_RT_AR_QT, F_RT_AR_UT, F_RT_AR_YT
      -- R_RT_AR, R_RT_AR_QT, R_RT_AR_UT, R_RT_AR_YT  
      -- T_RT_AR, T_RT_AR_QT, T_RT_AR_UT, T_RT_AR_YT
      -- These columns will need to be removed from any downstream models that reference them

    FROM zuora_revenue_invoice_accounting_summary

)

SELECT *
FROM renamed

SELECT *
FROM renamed