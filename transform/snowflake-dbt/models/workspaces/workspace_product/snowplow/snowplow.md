{% docs wk_rpt_daily_code_suggestion_metrics %}

This table tracks daily metrics for code suggestion events from the GitLab AI Gateway.
It focuses specifically on AI Gateway requests (rather than IDE events) by filtering for
feature_category = 'code_suggestions' and app_id = 'gitlab_ai_gateway' from the 
mart_behavior_structured_event_ai_gateway_flattened table.

IMPORTANT NOTE: Prior to 2024-11-12, the 'request_code_suggestions' action was used for all code suggestion events.
After 2024-11-12, the team split code_suggestions into smaller unit primitives: 'request_complete_code'
and 'request_generate_code'. This change was implemented in MR: 
https://gitlab.com/gitlab-org/modelops/applied-ml/code-suggestions/ai-assist/-/merge_requests/1557

This historical change should be considered when analyzing trends over time, as the event
actions are not directly comparable before and after the transition date.

{% enddocs %}