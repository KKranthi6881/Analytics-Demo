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
     AND (ticket_status = 'closed'
       OR ticket_status = 'solved')
     AND ticket_subject IS NOT NULL
     AND LENGTH(ticket_subject) > 10

    {% if is_incremental() %}

      AND synced_at > (SELECT MAX(synced_at) FROM {{this}})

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
        DISTINCT {{ this.schema }}.clean_content(content_text=>ticket_comments.ticket_comment_body_text),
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
 LIMIT 10

), analyzed AS (

SELECT filtered.ticket_id,
       filtered.ticket_subject,
       filtered.ticket_description,
       {{ this.schema }}.analyze_ticket(comments => CONCAT(filtered.ticket_id, ' ',
                                         filtered.ticket_subject , ' ',
                                         filtered.ticket_description, ' ',
                                         filtered.comments),
                      is_prod      => FALSE),
       filtered.synced_at
  FROM filtered

)

  SELECT *
  FROM analyzed