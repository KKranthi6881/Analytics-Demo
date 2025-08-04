WITH zuora_revenue_accounting_type AS (

    SELECT *
    FROM {{source('zuora_revenue_share','zuora_revenue_share_accounting_type')}}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY revenueaccounttypeid ORDER BY incrementalrefreshdate DESC) = 1

), renamed AS (

    SELECT 
    
      revenueaccounttypeid::VARCHAR                             AS accounting_type_id,
      revenueaccounttypename::VARCHAR                           AS accounting_type_name,
      wf_type::VARCHAR                                          AS waterfall_type,
      wf_summ_type::VARCHAR                                     AS waterfall_summary_type,
      revenue_summary::VARCHAR                                  AS revenue_summary_type,
      balance_sheet_acct_flag::VARCHAR                          AS is_balance_sheet_account,
      p_l_acct_flag::VARCHAR                                    AS is_p_l_account,
      cost_flag::VARCHAR                                        AS is_cost,
      vc_acct_flag::VARCHAR                                     AS is_variable_consideration_account,
      vc_clr_acct_flag::VARCHAR                                 AS is_variable_consideration_clearing_account,
      incl_in_netting_flag::VARCHAR                             AS is_include_in_netting,
      incl_in_manual_je_flag::VARCHAR                           AS is_include_in_manual_journal_entry,
      waterfall_flag::VARCHAR                                   AS is_waterfall_account,
      revenueclientid::NUMBER                                   AS client_id,
      createdby::VARCHAR                                        AS accounting_type_created_by,
      createddate::DATETIME                                      AS accounting_type_created_date,
      updateby::VARCHAR                                         AS accounting_type_updated_by,
      updateddate::DATETIME                                     AS accounting_type_updated_date,
      incrementalrefreshdate::DATETIME                         AS incremental_update_date,
      allow_mapping_flag::VARCHAR                               AS is_mapping_allowed,
      def_offset_flag::VARCHAR                                  AS is_deferred_offset,
      enabled_flag::VARCHAR                                     AS is_enabled,
      payables_acct_flag::VARCHAR                               AS is_payables_account,
      rev_offset_flag::VARCHAR                                  AS is_revenue_offset,
      rev_display_seq::NUMBER                  AS revenue_display_sequence

    FROM zuora_revenue_accounting_type

)

SELECT *
FROM renamed
