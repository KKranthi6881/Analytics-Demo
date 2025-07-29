WITH zuora_revenue_approval_detail AS (

    SELECT *
    FROM {{source('zuora_revenue_share','zuora_revenue_share_approval_detail')}}
    QUALIFY ROW_NUMBER() OVER (PARTITION BY rcapproverid, approversequence, approvalruleid ORDER BY incrementalrefreshdate DESC) = 1

), renamed AS (

    SELECT
    
    {{ dbt_utils.generate_surrogate_key(['rcapproverid', 'approversequence', 'approvalruleid']) }}  AS primary_key,
    rcapproverid::VARCHAR                                                                   AS revenue_contract_approval_id, 
    revenuecontractid::VARCHAR                                                              AS revenue_contract_id, 
    approverobjecttype::VARCHAR                                                             AS approval_object_type, 
    approvalstatus::VARCHAR                                                                 AS approval_status, 
    approvercomments::VARCHAR                                                               AS approver_comments, 
    approvedbyuser::VARCHAR                                                                 AS approved_by_user_id, 
    approvedbyusername::VARCHAR                                                             AS approved_by_user_name, 
    approvaldate::DATETIME                                                                  AS approval_date, 
    approvalpendingsincedate::DATETIME                                                      AS pending_since, 
    approvedbyuser::VARCHAR                                                                 AS approver_user_id, 
    approvername::VARCHAR                                                                   AS approver_user_name, 
    approversequence::VARCHAR                                                               AS approver_sequence, 
    approverruleid::VARCHAR                                                                 AS approver_rule_id, 
    approvalrulename::VARCHAR                                                               AS approval_rule_name, 
    approvalruletype::VARCHAR                                                               AS approval_type, 
    approvalruledescription::VARCHAR                                                        AS approval_rule_description, 
    revenuebookid::VARCHAR                                                                  AS book_id, 
    revenueclientid::VARCHAR                                                                AS client_id, 
    approvercreatedby::VARCHAR                                                              AS revenue_contract_approval_created_by, 
    approvercreateddate::DATETIME                                                           AS revenue_contract_approval_created_date, 
    approverupdatedby::VARCHAR                                                              AS revenue_contract_approval_updated_by, 
    approverupdateddate::DATETIME                                                           AS revenue_contract_approval_updated_date, 
    rcrulecreatedby::VARCHAR                                                                AS revenue_contract_rule_created__by, 
    rcrulecreateddate::DATETIME                                                             AS revenue_contract_rule_created_date, 
    rcruleupdatedby::VARCHAR                                                                AS revenue_contract_rule_updated_by, 
    rcruleupdateddate::DATETIME                                                             AS revenue_contract_rule_updatd_date, 
    approvalrulecreatedby::VARCHAR                                                          AS approval_rule_created_by, 
    approvalrulecreateddate::DATETIME                                                       AS approval_rule_created_date, 
    approvalruleupdatedby::VARCHAR                                                          AS approval_rule_updated_by, 
    approvalruleupdateddate::DATETIME                                                       AS approval_rule_updated_date, 
    incrementalrefreshdate::DATETIME                                                        AS incremental_update_date, 
    approvalrulestartdate::DATETIME                                                         AS approval_start_date, 
    approvalruleenddate::DATETIME                                                           AS approval_end_date, 
    rcruleid::VARCHAR                                                                       AS revenue_contract_rule_id, 
    rcruleruleid::VARCHAR                                                                   AS revenue_contract_rule_rule_id, 
    rcruleobjecttype::VARCHAR                                                               AS revenue_contract_rule_object_type, 
    rev_schd_flag::VARCHAR                                                                  AS is_revenue_schedule, 
    override_approver_flag::VARCHAR                                                         AS is_override_approve, 
    func_name::VARCHAR                                                                      AS function_name, 
    approverruleid::VARCHAR                                                                 AS rule_id, 
    rc_rev_rel_appr_flag::VARCHAR                                                           AS is_revenue_contract_revenue_rel_approver, 
    appr_removal_flag::VARCHAR                                                              AS is_approval_removal, 
    rule_rev_rel_appr_flag::VARCHAR                                                         AS is_rule_revenue_approve

    FROM zuora_revenue_approval_detail

)

SELECT *
FROM renamed