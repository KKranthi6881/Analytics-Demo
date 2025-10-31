{{ config(

    materialized = "incremental",
    unique_key = "ticket_id",
    full_refresh = only_force_full_refresh(),
    on_schema_change = "sync_all_columns",
    tags=["zendesk", "ai_processed"]
) }}

WITH base AS (

  SELECT ticket_id,
         ticket_subject,
         ticket_description,
         synced_at
    FROM {{ ref('zendesk_fivetran_ticket_source') }}
   WHERE created_at >= DATEADD('year', -3, CURRENT_DATE())
     AND (ticket_form_id = '426148'         -- self-managed
       OR ticket_form_id = '334447'         -- saas
       OR ticket_form_id = '360001264259'   -- emergencies
       OR ticket_form_id = '4414917877650') -- dedicated
     AND (ticket_status = 'closed')
     AND ticket_subject IS NOT NULL
     AND LENGTH(ticket_subject) > 10

    {% if is_incremental() %}

      AND ticket_id NOT IN (SELECT ticket_id FROM {{this}})

    {% endif %}

), ticket_comments AS (

  SELECT ticket_id,
         ticket_comment_id,
         ticket_comment_body_text
    FROM {{ ref('zendesk_fivetran_ticket_comment_source') }}

), ticket_tags AS (

  SELECT ticket_id,
         tag_name
    FROM {{ ref('zendesk_fivetran_ticket_tag_source') }}

), filtered AS (

  SELECT
    base.ticket_id,
    base.ticket_subject,
    base.ticket_description,
    -- Use ZenDesk tags to remove non-relevant tickets
    NULLIF(
        LISTAGG(DISTINCT CASE
            WHEN ticket_tags.tag_name LIKE '%trial%'
            OR ticket_tags.tag_name IN (
                'free_plan', 'free_customer', 'free_user_emergency_note', 'autoclose-2fa-free',
                'autoclose_2fa_free', 'autoclose_alliance_partner_form', 'autoclose_gl_dedicated_form',
                'autoclose_namesquatting_free', 'autoclose_nonapproved_users', 'autoclose_security',
                'autoclose_sm_free', 'autoclose_support_hold', 'autoreply_ip_blocked', 'autoreply_prospect_free',
                'autoreply_saas_free', 'auto_reply_free_plan', 'autoresponder_free_tickets', 'autoresponder_gdpr',
                'autowork_account_blocked', 'autowork_account_locked', 'autowork_forgot_password',
                'autowork_namesquatting', 'autowork_no_confirmation_email', 'autowork_notification_emails',
                'agent_identified_free_user', 'close_unmonitored_inbox', 'closed_unassociated_ticket',
                'email_suppression_autochecked', 'free_customer', 'saas_account_access_issues_locked',
                'submitted_via_gitlab_email', 'verification_requested', 'stage-needsorg'
            )
            THEN ticket_tags.tag_name
            ELSE NULL
        END, ', '), ''
    ) AS remove_tags,

    -- Enhanced comment processing with text reduction
    LISTAGG(
        DISTINCT "{{ this.database }}".{{ this.schema }}.clean_content(content_text=>ticket_comments.ticket_comment_body_text),
        '\n\n'
    ) AS comments,
    MAX(base.synced_at) AS synced_at
   FROM base
   LEFT JOIN ticket_comments
     ON base.ticket_id = ticket_comments.ticket_id
   LEFT JOIN ticket_tags
     ON base.ticket_id = ticket_tags.ticket_id
    AND (base.ticket_description IS NOT NULL
      OR LENGTH(COALESCE(ticket_comments.ticket_comment_body_text, '')) > 0)
    AND NOT UPPER(TRIM(ticket_comments.ticket_comment_body_text)) LIKE ANY ('## ORGANIZATION NOTES%',
                                                                            '--- ## ORGANIZATION NOTES%',
                                                                            '## THIS ORGANIZATION HAS THE FOLLOWING ACTIVE SUBSCRIPTION TYPES%')
  GROUP BY base.ticket_id,
           base.ticket_subject,
           base.ticket_description
  HAVING remove_tags IS NULL

), analyzed AS (

  SELECT filtered.ticket_id,
         filtered.ticket_subject,
         filtered.ticket_description,
         "{{ this.database }}".{{ this.schema }}.analyze_ticket(comments => CONCAT(filtered.ticket_id, ' ',
                                           filtered.ticket_subject , ' ',
                                           filtered.ticket_description, ' ',
                                           filtered.comments),
                        is_prod      => {% if target.name == 'prod' %} 'TRUE' {% else %} 'FALSE' {% endif %} ) AS ai_processed_results,
                        -- this parameter is set to TRUE, only if it in production to reduce the AI processing costs
                        -- for testing on purpose, set this param to TRUE
         filtered.synced_at
  FROM filtered
  -- Do some rows limitations for the testing
  -- full run will happen only on PROD
  {% if target.name != 'prod' %}

    LIMIT 10 {% else %}

  {% endif %}

), formatted AS (

  SELECT ticket_id,
         ticket_subject,
         ticket_description,
         TRY_PARSE_JSON(REPLACE(REPLACE(ai_processed_results,'```',''),'json','')) AS ai_processed_results,
         synced_at
    FROM analyzed

), final AS (

  SELECT ticket_id,
         ticket_subject,
         ticket_description,
         TRY_PARSE_JSON(REPLACE(TRY_PARSE_JSON(ai_processed_results):"choices"[0]:"messages",'\n',''))[0]
                                                                               AS ai_processed_results,
         DATEADD('sec', ai_processed_results:created, '1970-01-01')::TIMESTAMP AS created,
         ai_processed_results:model::VARCHAR                                   AS model,
         ai_processed_results:usage:completion_tokens                          AS completion_tokens,
         ai_processed_results:usage:prompt_tokens::NUMBER                      AS prompt_tokens,
         ai_processed_results:usage:total_tokens::NUMBER                       AS total_tokens,
         synced_at                                                             AS synced_at
    FROM formatted

)

  SELECT ticket_id::NUMBER                               AS ticket_id,
         ticket_subject::VARCHAR                         AS ticket_subject,
         ticket_description::VARCHAR                     AS ticket_description,
         ai_processed_results:summary::VARCHAR           AS summary,
         ai_processed_results:features::VARCHAR          AS features,
         ai_processed_results:current_version::VARCHAR   AS current_version,
         ai_processed_results:source_version::VARCHAR    AS source_version,
         ai_processed_results:upgraded_versions::VARCHAR AS upgraded_versions,
         ai_processed_results:issues::VARCHAR            AS issues,
         ai_processed_results:sentiment::VARCHAR         AS sentiment,
         ai_processed_results:sentiment_reason::VARCHAR  AS sentiment_reason,
         ai_processed_results:severity::VARCHAR          AS severity,
         ai_processed_results:severity_reason::VARCHAR   AS severity_reason,
         ai_processed_results:status::VARCHAR            AS status,
         ai_processed_results:status_reason::VARCHAR     AS status_reason,
         ai_processed_results:trends::VARCHAR            AS trends,
         ai_processed_results:issue_type::VARCHAR        AS issue_type,
         ai_processed_results:category::VARCHAR          AS category,
         ai_processed_results:product_group::VARCHAR     AS product_group,
         ai_processed_results:product_area::VARCHAR      AS product_area,
         model::VARCHAR                                  AS model,
         completion_tokens::NUMBER                       AS completion_tokens,
         prompt_tokens ::NUMBER                          AS prompt_tokens,
         total_tokens::NUMBER                            AS total_tokens,
         created::TIMESTAMP                              AS created,
         synced_at::TIMESTAMP                            AS synced_at
  FROM final