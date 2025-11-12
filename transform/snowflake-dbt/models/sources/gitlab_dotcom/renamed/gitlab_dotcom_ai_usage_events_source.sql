WITH source AS (

    SELECT *
    FROM {{ ref('gitlab_dotcom_ai_usage_events_dedupe_source') }}
    
), renamed AS (

    SELECT
      id::NUMBER                AS ai_usage_event_id,
      namespace_id::NUMBER      AS namespace_id,
      created_at::TIMESTAMP     AS created_at,
      organization_id::NUMBER   AS organization_id,
      timestamp::TIMESTAMP      AS event_at,
      event::NUMBER             AS ai_usage_event,
      -- event enum at https://gitlab.com/gitlab-org/gitlab/-/blob/017388152b1df331571603724b4839fdf55dd235/ee/lib/gitlab/tracking/ai_tracking.rb
      CASE event
        WHEN 1 THEN 'code_suggestions_requested'
        WHEN 2 THEN 'code_suggestion_shown_in_ide'
        WHEN 3 THEN 'code_suggestion_accepted_in_ide'
        WHEN 4 THEN 'code_suggestion_rejected_in_ide'
        WHEN 5 THEN 'code_suggestion_direct_access_token_refresh'
        WHEN 6 THEN 'request_duo_chat_response'
        WHEN 7 THEN 'troubleshoot_job'
        WHEN 8 THEN 'agent_platform_session_created'
        WHEN 9 THEN 'agent_platform_session_started'
        WHEN 10 THEN 'encounter_duo_code_review_error_during_review'
        WHEN 11 THEN 'find_no_issues_duo_code_review_after_review'
        WHEN 12 THEN 'find_nothing_to_review_duo_code_review_on_mr'
        WHEN 13 THEN 'post_comment_duo_code_review_on_diff'
        WHEN 14 THEN 'react_thumbs_up_on_duo_code_review_comment'
        WHEN 15 THEN 'react_thumbs_down_on_duo_code_review_comment'
        WHEN 16 THEN 'request_review_duo_code_review_on_mr_by_author'
        WHEN 17 THEN 'request_review_duo_code_review_on_mr_by_non_author'
        WHEN 18 THEN 'excluded_files_from_duo_code_review'
        WHEN 19 THEN 'agent_platform_session_finished'
        WHEN 20 THEN 'agent_platform_session_dropped'
        WHEN 21 THEN 'agent_platform_session_stopped'
        WHEN 22 THEN 'agent_platform_session_resumed'
        WHEN 23 THEN 'start_mcp_tool_call'
        WHEN 24 THEN 'finish_mcp_tool_call'
      END AS ai_usage_event_name,
      user_id::NUMBER           AS user_id

    FROM source

)

SELECT *
FROM renamed
