{{
  config(
    materialized='table',
    tags=[]
  )
}}

{{ 
    simple_cte([
        ('gs_company', 'company'),
        ('call_to_action', 'call_to_action'),
        ('success_plan', 'success_plan'),
        ('gitlab_success_epics', 'gitlab_customer_success_epics_source')
    ]) 
}},

final AS (
    SELECT 
        gitlab_success_epics.id, 
        gitlab_success_epics.group_id, 
        gitlab_success_epics.parent_id, 
        gitlab_success_epics.title, 
        COALESCE(gitlab_success_epics.due_date, DATE_FROM_PARTS(YEAR(CURRENT_DATE())+1, 1, 31))     AS due_date, -- filling in last day of quarter for cleaner gs injestion
        gitlab_success_epics.created_at, 
        gitlab_success_epics.updated_at, 
        gitlab_success_epics.state, 
        COALESCE(gitlab_success_epics.use_case, 'Other')                                            AS use_case, -- filling in use_case for cleaner gs injestion
        gitlab_success_epics.sp_objective, 
        COALESCE(gitlab_success_epics.status, 'Not Started')                                        AS status, -- filling in status for cleaner gs injestion
        gitlab_success_epics.verifiable_outcome, 
        gitlab_success_epics.uploaded_at, 
        gitlab_success_epics.is_deleted, 

        gs_company.name                                                                             AS gs_company_name, 

        success_plan.name                                                                           AS gs_success_plan_name, 
        success_plan.gsid                                                                           AS gs_success_plan_id,
        success_plan.company_id                                                                     AS gs_company_id, 
        success_plan.success_plan_link_gc                                                           AS success_plan_link, 

        call_to_action.gsid                                                                         AS gs_call_to_action_id,

        TRIM(
            iff(gitlab_success_epics.due_date is null, 'Due Date is missing. ', '') ||
            iff(gitlab_success_epics.use_case is null, 'Use Case is missing. ', '') ||
            iff(gitlab_success_epics.status is null, 'Status is missing.', '')
        )                                                                                           AS missing_fields_message

    FROM gitlab_success_epics
        LEFT JOIN success_plan ON gitlab_success_epics.group_id = success_plan.git_labcom_group_id_gc
        LEFT JOIN call_to_action ON gitlab_success_epics.id = call_to_action.git_lab_objective_id_gc
        LEFT JOIN gs_company ON success_plan.company_id = gs_company.gsid
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY gitlab_success_epics.id
        ORDER BY gs_company.arr DESC NULLS LAST, success_plan.gsid DESC NULLS LAST
    ) = 1 --potentially remove any duplicates of success_plans or call_to_action records.

)

SELECT * 
FROM final 