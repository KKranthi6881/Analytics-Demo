{{ 
    simple_cte([
        ('gs_company', 'company'),
        ('success_plan', 'success_plan'),
        ('gitlab_labels', 'gitlab_dotcom_customer_success_labels_source'),
        ('dim_epic', 'dim_epic')
    ]) 
}},

call_to_action as (
    select 
        *, 
        REPLACE(git_lab_objective_id_gc, 'gid://gitlab/Epic/', '')::INT AS objective_id
    from {{ ref('call_to_action') }}
),

final AS (
    SELECT 
        dim_epic.epic_id, 
        dim_epic.dim_group_id,
        dim_epic.parent_id, 
        dim_epic.epic_title, 
        COALESCE(gitlab_labels.due_date, DATE_FROM_PARTS(YEAR(CURRENT_DATE())+1, 1, 31))            AS due_date, -- filling in last day of quarter for cleaner gs injestion
        dim_epic.created_at, 
        dim_epic.updated_at, 
        dim_epic.state_id, 
        COALESCE(gitlab_labels.use_case, 'Other')                                                   AS use_case, -- filling in use_case for cleaner gs injestion
        gitlab_labels.sp_objective, 
        COALESCE(gitlab_labels.status, 'Not Started')                                               AS status, -- filling in status for cleaner gs injestion
        gitlab_labels.verifiable_outcome, 
        gitlab_labels.is_deleted, 
        dim_epic.epic_url                                                                           AS epic_url, 

        gs_company.name                                                                             AS gs_company_name, 

        success_plan.name                                                                           AS gs_success_plan_name, 
        success_plan.gsid                                                                           AS gs_success_plan_id,
        success_plan.company_id                                                                     AS gs_company_id, 
        success_plan.success_plan_link_gc                                                           AS success_plan_link, 

        call_to_action.gsid                                                                         AS gs_call_to_action_id,

        TRIM(
            iff(gitlab_labels.due_date is null, 'Due Date is missing. ', '') ||
            iff(gitlab_labels.use_case is null, 'Use Case is missing. ', '') ||
            iff(gitlab_labels.status is null, 'Status is missing.', '')
        )                                                                                           AS missing_fields_message

    FROM dim_epic
        LEFT JOIN gitlab_labels ON gitlab_labels.customer_success_epic_id = dim_epic.epic_id
        LEFT JOIN success_plan ON dim_epic.dim_group_id = success_plan.git_labcom_group_id_gc
        LEFT JOIN call_to_action ON dim_epic.epic_id = call_to_action.objective_id
        LEFT JOIN gs_company ON success_plan.company_id = gs_company.gsid
    WHERE 
        dim_epic.epic_data_source = 'customer_success'
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY dim_epic.epic_id
        ORDER BY gs_company.arr DESC NULLS LAST, success_plan.gsid DESC NULLS LAST
    ) = 1 --potentially remove any duplicates of success_plans or call_to_action records.

)

SELECT * 
FROM final 