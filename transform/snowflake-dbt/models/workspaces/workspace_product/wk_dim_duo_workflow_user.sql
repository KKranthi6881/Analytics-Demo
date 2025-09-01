{{ config(
    materialized = 'table',
    tags = ["mnpi_exception", "product"]
) }}

{{ simple_cte([
    ('mart_behavior_structured_event', 'mart_behavior_structured_event')
    ])
}},

/*
    This dimension model represents the relationship between users, namespaces, and workflows.
    Following Kimball dimensional modeling principles, this serves as a bridge table
    connecting users to workflows, with the namespace as additional context.
*/

final AS (
    
SELECT DISTINCT
    CONCAT(COALESCE(event_value, ''), COALESCE(dim_instance_id, '')) AS workflow_id,
    gitlab_global_user_id,
    deployment_type,
    ultimate_parent_namespace_id,
    dim_instance_id,
    dim_installation_id,
    host_name
FROM mart_behavior_structured_event
WHERE 
    event_action IN (
        'request_duo_workflow', 
        'request_duo_workflow_success', 
        'request_duo_workflow_failure', 
        'duo_workflow_tool_failure', 
        'duo_workflow_tool_success',
        'resume_duo_workflow',
        'pause_duo_workflow',
        'retry_request_duo_workflow',
        'tokens_per_user_request_prompt',
        'message_duo_workflow'  -- seems to be broken - not firing frequently enough
    )
    AND app_id = 'gitlab_duo_workflow'

)

SELECT *
FROM final