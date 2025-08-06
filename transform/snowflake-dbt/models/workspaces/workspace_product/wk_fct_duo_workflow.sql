{{ config(
    materialized = 'table',
    tags = ["mnpi_exception", "product"]
) }}

{{ simple_cte([
    ('mart_behavior_structured_event', 'mart_behavior_structured_event'),
    ('dim_subscription', 'dim_subscription'),
    ('dim_crm_account', 'dim_crm_account'),
    ('mart_arr_all_weekly', 'mart_arr_weekly_with_zero_dollar_charges'),
    ('map_installation_subscription_product', 'map_installation_subscription_product')
    ])
}},

/*
    This fact model captures comprehensive workflow metrics and statuses.
    It follows Kimball dimensional modeling principles by focusing on
    measurable workflow events and linking to appropriate dimensions.
    Each row represents a single workflow with its metrics and attributes.
*/

duo_workflow_events AS (

  SELECT 
    -- Timestamp and identification columns
    behavior_at,
    behavior_date,
    ultimate_parent_namespace_id,
    gitlab_global_user_id,
    behavior_structured_event_pk,
    dim_instance_id,
    dim_installation_id,
    deployment_type,
    gsc_correlation_id,
    -- Event classification columns
    event_action,
    event_category,
    event_property,
    event_value AS workflow_id,
    -- User/namespace metadata
    gsc_is_gitlab_team_member,  
    namespace_is_internal,
    -- Derived fields for workflow analysis
    IFF(event_action = 'request_duo_workflow', event_category, NULL) 
      AS duo_workflow_request_category,
    IFF(event_property = 'cancelled_by_user', TRUE, FALSE) 
      AS workflow_cancelled_by_user,
    -- Token usage metrics
    input_tokens,
    output_tokens,
    total_tokens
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


), 

workflows_and_accounts_prep AS (

-- dotcom
  SELECT DISTINCT 
    a.dim_crm_account_id,
    a.dim_parent_crm_account_id,
    a.crm_account_name,
    a.parent_crm_account_name,
    e.workflow_id,
    e.ultimate_parent_namespace_id::VARCHAR AS product_entity_id,    
    e.deployment_type,
    ZEROIFNULL(MAX(arr.quantity)) AS seats -- used to give preference to show one account per namespace
  FROM duo_workflow_events AS e
  INNER JOIN dim_subscription AS subscription
    ON subscription.namespace_id = e.ultimate_parent_namespace_id
    AND e.behavior_date BETWEEN subscription.term_start_date 
      AND subscription.term_end_date
  INNER JOIN dim_crm_account AS a
    ON a.dim_crm_account_id = subscription.dim_crm_account_id
  LEFT JOIN mart_arr_all_weekly AS arr
    ON arr.dim_crm_account_id = subscription.dim_crm_account_id
    AND arr.arr_week = DATE_TRUNC('week', e.behavior_date)
  GROUP BY 1,2,3,4,5,6,7

  UNION All

-- sm/dedicated
  SELECT DISTINCT 
    a.dim_crm_account_id,
    a.dim_parent_crm_account_id,
    a.crm_account_name,
    a.parent_crm_account_name,
    e.workflow_id,
    e.dim_installation_id::VARCHAR AS product_entity_id,    
    e.deployment_type,
    ZEROIFNULL(MAX(arr.quantity)) AS seats -- used to give preference to show one account per namespace
  FROM duo_workflow_events AS e
  INNER JOIN map_installation_subscription_product
    ON e.dim_installation_id = map_installation_subscription_product.dim_installation_id
    AND map_installation_subscription_product.date_actual = e.behavior_date
  LEFT JOIN dim_crm_account AS a
    ON a.dim_crm_account_id = map_installation_subscription_product.dim_crm_account_id
  LEFT JOIN mart_arr_all_weekly AS arr
    ON arr.dim_crm_account_id = map_installation_subscription_product.dim_crm_account_id
    AND arr.arr_week = DATE_TRUNC('week', e.behavior_date)
  GROUP BY 1,2,3,4,5,6,7



), 

/*
Choose the account with the highest seat count when multiple accounts
are associated with the same namespace+workflow.
Example as of 2025-04-07: crm_account_name Thomas Bastian and 
CompareTheMarket - both associated with top level namespace 12489339
*/
account_workflow AS (

  SELECT 
    *
  FROM workflows_and_accounts_prep
  QUALIFY ROW_NUMBER() OVER(PARTITION BY workflow_id ORDER BY seats DESC) = 1

), 

first_actions AS ( -- first event in the duo workflow 
/* Only workflows starting with a request_duo_workflow event are
 included in the final result as valid workflows.
 An uncommon edgecase exists in the data where a unique workflow_id 
 starts with a request_duo_workflow_failure event. This scenario is not a valid workflow. 
*/

  SELECT 
    workflow_id,
    event_action AS first_action,
    behavior_at AS first_timestamp,
    ultimate_parent_namespace_id,
    IFF(duo_workflow_request_category IN ('GitLabWorkflow', 'Workflow'), 'software_development', duo_workflow_request_category)
          AS duo_workflow_request_category
  FROM duo_workflow_events
  WHERE event_action != 'tokens_per_user_request_prompt'
  QUALIFY ROW_NUMBER() OVER (PARTITION BY workflow_id ORDER BY behavior_at ASC) = 1

), 

last_actions AS ( -- last event in the duo workflow

  SELECT 
    workflow_id,
    event_action AS last_action,
    behavior_at AS last_timestamp
  FROM duo_workflow_events
  WHERE event_action != 'tokens_per_user_request_prompt'
  QUALIFY ROW_NUMBER() OVER (PARTITION BY workflow_id ORDER BY behavior_at DESC) = 1

), 

tokens AS (

  SELECT 
    workflow_id,
    MIN(behavior_date) AS behavior_date,  -- Start date of the workflow
    SUM(input_tokens) AS input_tokens,
    SUM(output_tokens) AS output_tokens,
    SUM(total_tokens) AS overall_tokens
  FROM duo_workflow_events
  WHERE event_action = 'tokens_per_user_request_prompt'
  GROUP BY 
    workflow_id

), 

workflow_actions AS ( -- Grouping metrics for workflows

  SELECT 
    m.workflow_id,
    f.ultimate_parent_namespace_id, --namespace identifier associated with first workflow request event
    m.dim_installation_id,
    m.deployment_type,
    f.first_timestamp,
    l.last_timestamp,
    f.first_action,
    l.last_action,
    f.duo_workflow_request_category, --event_category associated with first workflow request event
    MIN(m.behavior_date) AS workflow_start_date,  -- Start date of the workflow
    COUNT(DISTINCT m.ultimate_parent_namespace_id) AS count_namespaces,
    ARRAY_AGG(DISTINCT m.ultimate_parent_namespace_id) 
      WITHIN GROUP (ORDER BY m.ultimate_parent_namespace_id) 
      AS ultimate_parent_namespace_ids, -- array including all top level namespace ids associated with all events sharing a workflow_id
    COUNT(DISTINCT gitlab_global_user_id) AS count_users,
    MAX(m.workflow_cancelled_by_user) AS workflow_cancelled_by_user,
    MAX(
      IFF(m.event_action = 'resume_duo_workflow', TRUE, FALSE)
    ) AS is_resumed,
    -- All event actions for status determination
    LISTAGG(DISTINCT m.event_action, ', ') 
      WITHIN GROUP (ORDER BY m.event_action) AS event_action_array,      
    MAX(m.namespace_is_internal) AS namespace_is_internal,
    MAX(m.gsc_is_gitlab_team_member) AS gsc_is_gitlab_team_member,
    CASE WHEN MAX(m.namespace_is_internal) = TRUE OR MAX(m.gsc_is_gitlab_team_member) = TRUE THEN TRUE 
      WHEN MAX(m.namespace_is_internal) = FALSE OR MAX(m.gsc_is_gitlab_team_member) = FALSE THEN FALSE END 
      AS is_internal_usage_any,
    COUNT(DISTINCT IFF( m.event_action = 'duo_workflow_tool_success', gsc_correlation_id, null)) AS count_tool_successes,
    COUNT(DISTINCT IFF( m.event_action = 'duo_workflow_tool_failure', gsc_correlation_id, null)) AS count_tool_failures,
    COUNT(DISTINCT IFF( m.event_action = 'resume_duo_workflow', gsc_correlation_id, null)) AS count_resume_flow,
    COUNT(DISTINCT IFF( m.event_action = 'pause_duo_workflow', gsc_correlation_id, null)) AS count_pause_flow,
    COUNT(DISTINCT IFF( m.event_action = 'retry_request_duo_workflow', gsc_correlation_id, null)) AS count_retry_flow,
    COUNT(DISTINCT IFF( m.event_action = 'request_duo_workflow_success', gsc_correlation_id, null)) AS count_flow_successes,
    COUNT(DISTINCT IFF( m.event_action = 'request_duo_workflow_failure', gsc_correlation_id, null)) AS count_flow_failures,
    COUNT(DISTINCT IFF( m.event_action = 'message_duo_workflow', gsc_correlation_id, null)) AS count_messages,
    COUNT(DISTINCT gsc_correlation_id) AS total_unique_interactions,
    COUNT(DISTINCT behavior_structured_event_pk) AS total_api_calls,
    MAX(IFF(m.event_action = 'request_duo_workflow_success', TRUE, FALSE)) AS has_flow_success,
    MAX(IFF(m.event_action = 'request_duo_workflow_failure', TRUE, FALSE)) AS has_flow_failure,
    MAX(IFF(m.event_action = 'duo_workflow_tool_success', TRUE, FALSE)) AS has_tool_success,
    MAX(IFF(m.event_action = 'duo_workflow_tool_failure', TRUE, FALSE)) AS has_tool_failure,
    MAX(IFF(m.event_action = 'resume_duo_workflow', TRUE, FALSE)) AS has_flow_resume,
    MAX(IFF(m.event_action = 'pause_duo_workflow', TRUE, FALSE)) AS has_flow_pause,
    MAX(IFF(m.event_action = 'retry_request_duo_workflow', TRUE, FALSE)) AS has_flow_retry,
    MAX(IFF(m.event_action = 'tokens_per_user_request_prompt', TRUE, FALSE)) AS has_token_usage,
    MAX(IFF(m.event_action = 'message_duo_workflow', TRUE, FALSE)) AS has_flow_message
  FROM duo_workflow_events AS m
  INNER JOIN first_actions AS f 
    ON m.workflow_id = f.workflow_id
  INNER JOIN last_actions AS l 
    ON m.workflow_id = l.workflow_id
  WHERE m.event_action != 'tokens_per_user_request_prompt'
  GROUP BY 1,2,3,4,5,6,7

), 

final AS (

SELECT DISTINCT
    -- Workflow identification and timing
    w.workflow_id,
    w.workflow_start_date,
    w.first_timestamp,
    w.last_timestamp,
    ROUND(
      DATEDIFF(SECOND, w.first_timestamp, w.last_timestamp) / 60.0, 
      2
    ) AS workflow_duration_minutes,
    -- Namespace/user information
    w.ultimate_parent_namespace_id,  -- From first request
    w.ultimate_parent_namespace_ids, -- All namespaces where events occurred
    w.namespace_is_internal,
    w.dim_installation_id,
    w.deployment_type,
    w.count_namespaces,
    w.gsc_is_gitlab_team_member,
    w.is_internal_usage_any,
    -- Account information 
    a.dim_crm_account_id,
    a.dim_parent_crm_account_id,
    a.crm_account_name,
    a.parent_crm_account_name,
    -- User information
    w.count_users,
    -- Workflow metadata
    w.duo_workflow_request_category,
    w.event_action_array,
    -- Workflow status flags
    w.workflow_cancelled_by_user AS is_cancelled,
    w.is_resumed,
    -- Boolean columns for each flow stage
    w.has_flow_success,
    w.has_flow_failure,
    w.has_tool_success,
    w.has_tool_failure,
    w.has_flow_resume,
    w.has_flow_pause,
    w.has_flow_retry,
    w.has_token_usage,
    w.has_flow_message,
    -- Workflow status classification
    CASE 
      WHEN w.event_action_array LIKE '%duo_workflow_tool_failure%' 
        THEN 'Tool Fail'
      WHEN w.event_action_array LIKE '%request_duo_workflow_success%' 
        AND w.workflow_cancelled_by_user = TRUE 
        THEN 'Stopped'
      WHEN w.event_action_array LIKE '%request_duo_workflow_success%' 
        THEN 'Complete'
      WHEN w.event_action_array LIKE '%request_duo_workflow_failure%' 
        THEN 'Failure'
      ELSE 'Incomplete' 
    END AS workflow_status,
     -- Flow status classification -- new methodology
    CASE 
      WHEN w.event_action_array LIKE '%request_duo_workflow_success%' 
        AND w.workflow_cancelled_by_user = TRUE 
        THEN 'Stopped'
      WHEN w.event_action_array LIKE '%request_duo_workflow_success%' 
        THEN 'Complete'
      WHEN w.event_action_array LIKE '%request_duo_workflow_failure%' 
        THEN 'Failure'
      WHEN w.event_action_array LIKE '%duo_workflow_tool_success%' 
        THEN 'Tool Executed'
      ELSE 'Incomplete' 
    END AS flow_status,
    -- High-level finished status
    CASE 
      WHEN workflow_status = 'Stopped'
        THEN 'Unfinished'
      WHEN workflow_status = 'Incomplete' 
        THEN 'Unfinished'
      ELSE 'Finished' 
    END AS finished_status,
    -- Token usage metrics
    t.input_tokens,
    t.output_tokens,
    t.overall_tokens,
    -- Metadata
    w.count_tool_successes,
    w.count_tool_failures,
    w.count_resume_flow,
    w.count_pause_flow,
    w.count_retry_flow,
    w.count_flow_successes,
    w.count_flow_failures, 
    w.count_messages,
    w.last_action,
    w.total_unique_interactions,
    w.total_api_calls,
    -- Workflow Efficiency Metrics
    CASE 
      WHEN t.overall_tokens > 0 AND w.count_tool_successes > 0
      THEN ROUND(t.overall_tokens::FLOAT / w.count_tool_successes, 2)
      ELSE NULL 
    END AS tokens_per_successful_tool,
    -- Time efficiency  
    CASE 
      WHEN workflow_duration_minutes > 0 AND t.overall_tokens > 0
      THEN ROUND(t.overall_tokens / workflow_duration_minutes, 2)
      ELSE NULL 
    END AS tokens_per_minute,
    -- Success indicators for different business metrics
    CASE 
      WHEN flow_status = 'Complete' AND w.count_tool_successes > 0 THEN TRUE
      ELSE FALSE 
    END AS is_productive_workflow,
    -- Duration categorization
    CASE 
      WHEN workflow_duration_minutes <= 1 THEN 'Quick (≤1 min)'
      WHEN workflow_duration_minutes <= 5 THEN 'Short (1-5 min)'
      WHEN workflow_duration_minutes <= 15 THEN 'Medium (5-15 min)'
      WHEN workflow_duration_minutes <= 60 THEN 'Long (15-60 min)'
      ELSE 'Extended (>60 min)'
    END AS duration_category
  FROM workflow_actions AS w
  LEFT JOIN tokens AS t
    ON t.workflow_id = w.workflow_id
  LEFT JOIN account_workflow AS a
    ON a.workflow_id = w.workflow_id
  WHERE w.first_action = 'request_duo_workflow'  -- Filter out invalid workflows

)

SELECT *
FROM final