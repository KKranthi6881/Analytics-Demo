{{ simple_cte([
    ('prep_marketo_activity','prep_marketo_activity'),
    ('dim_marketing_contact_no_pii','dim_marketing_contact_no_pii'),
    ('bdg_marketing_contact_order','bdg_marketing_contact_order'),
    ('prep_crm_person','prep_crm_person'),
    ('sheetload_marketo_lead_scores_source','sheetload_marketo_lead_scores_source')
]) }}
    
, dim_marketing_contact AS (

    SELECT
        marketo_lead_id,
        sfdc_record_id,
        CASE
            WHEN MAX(bdg_marketing_contact_order.is_setup_for_company) = TRUE
              THEN TRUE
            ELSE FALSE
        END AS has_namespace_setup_for_company_use
    FROM dim_marketing_contact_no_pii
    LEFT JOIN bdg_marketing_contact_order
        ON dim_marketing_contact_no_pii.dim_marketing_contact_id = bdg_marketing_contact_order.dim_marketing_contact_id
    GROUP BY 1,2

), 

trial_self_managed_default AS (

  SELECT
    marketo_activity_sk,
    dim_marketo_person_id,
    activity_datetime,
    activity_date,
    'Form - Self-Managed Trial' AS activity_type,
    TRUE                        AS in_current_scoring_model,
    'Trial - Default'           AS scored_action,
    'Self-Managed - Default'    AS trial_type
  FROM prep_marketo_activity
  LEFT JOIN prep_crm_person
    ON prep_marketo_activity.dim_marketo_person_id = prep_crm_person.marketo_lead_id
  LEFT JOIN dim_marketing_contact
    ON prep_crm_person.sfdc_record_id = dim_marketing_contact.sfdc_record_id
  WHERE prep_crm_person.email_domain_type NOT IN ('Business email domain', 'Personal email domain')
    AND dim_marketing_contact.has_namespace_setup_for_company_use = FALSE
    AND prep_marketo_activity.activity_type = 'Form - Self-Managed Trial'

), 

trial_saas_default AS (

  SELECT
    marketo_activity_sk,
    dim_marketo_person_id,
    'Form - SaaS Trial' AS activity_type,
    TRUE                AS in_current_scoring_model,
    'Trial - Default'   AS scored_action,
    'SaaS - Default'    AS trial_type
  FROM prep_marketo_activity
  LEFT JOIN prep_crm_person
    ON prep_marketo_activity.dim_marketo_person_id = prep_crm_person.marketo_lead_id
  LEFT JOIN dim_marketing_contact
    ON prep_crm_person.sfdc_record_id = dim_marketing_contact.sfdc_record_id
  WHERE prep_crm_person.email_domain_type NOT IN ('Business email domain', 'Personal email domain')
    AND dim_marketing_contact.has_namespace_setup_for_company_use = FALSE
    AND LOWER(prep_marketo_activity.campaign_name) LIKE '%saas%'
    AND LOWER(prep_marketo_activity.campaign_name) LIKE '%trial%'

),

trial_self_managed_business AS (

  SELECT
    marketo_activity_sk,
    dim_marketo_person_id,
    'Form - Self-Managed Trial'  AS activity_type,
    TRUE                         AS in_current_scoring_model,
    'Trial - Business'           AS scored_action,
    'Self-Managed - Business'    AS trial_type
  FROM prep_marketo_activity
  LEFT JOIN prep_crm_person
    ON prep_marketo_activity.dim_marketo_person_id = prep_crm_person.marketo_lead_id
  LEFT JOIN dim_marketing_contact
    ON prep_crm_person.sfdc_record_id = dim_marketing_contact.sfdc_record_id
  WHERE (prep_crm_person.email_domain_type = 'Business email domain'
    OR (
      dim_marketing_contact.has_namespace_setup_for_company_use = TRUE
      AND prep_crm_person.email_domain_type != 'Personal email domain'
    ))
    AND prep_marketo_activity.activity_type = 'Form - Self-Managed Trial'

),

trial_saas_business AS (

  SELECT
    marketo_activity_sk,
    dim_marketo_person_id,
    'Form - SaaS Trial' AS activity_type,
    TRUE               AS in_current_scoring_model,
    'Trial - Business' AS scored_action,
    'SaaS - Business'  AS trial_type
  FROM prep_marketo_activity
  LEFT JOIN prep_crm_person
    ON prep_marketo_activity.dim_marketo_person_id = prep_crm_person.marketo_lead_id
  LEFT JOIN dim_marketing_contact
    ON prep_crm_person.sfdc_record_id = dim_marketing_contact.sfdc_record_id
  WHERE (prep_crm_person.email_domain_type = 'Business email domain'
    OR (
      dim_marketing_contact.has_namespace_setup_for_company_use = TRUE
      AND prep_crm_person.email_domain_type != 'Personal email domain'
    ))
    AND LOWER(prep_marketo_activity.campaign_name) LIKE '%saas%'
    AND LOWER(prep_marketo_activity.campaign_name) LIKE '%trial%'

),

final AS (

    SELECT DISTINCT
        prep_marketo_activity.marketo_activity_sk,
        prep_marketo_activity.dim_marketo_person_id,
        prep_marketo_activity.dim_marketo_activity_id,
        prep_marketo_activity.activity_date,
        prep_marketo_activity.activity_datetime,
        prep_marketo_activity.campaign_name,
        prep_marketo_activity.campaign_id,
        prep_marketo_activity.marketo_campaign_id,
        prep_marketo_activity.campaign_type,
        prep_marketo_activity.campaign_member_status,
        prep_marketo_activity.marketo_form_name,
        prep_marketo_activity.marketo_form_id,
        prep_marketo_activity.form_fields,
        prep_marketo_activity.marketo_webpage_id,
        prep_marketo_activity.marketo_query_parameters,
        prep_marketo_activity.marketo_referrer_url,
        prep_marketo_activity.marketo_form_client_ip_address_hash,
        prep_marketo_activity.linkedin_form_name,
        prep_marketo_activity.webpage,
        prep_marketo_activity.webpage_url,
        prep_marketo_activity.search_engine,
        prep_marketo_activity.search_query,
        prep_marketo_activity.activity_type_id,
        prep_marketo_activity.marketo_nurture,
        prep_marketo_activity.marketo_nurture_id,
        prep_marketo_activity.marketo_nurture_previous_track_id,
        prep_marketo_activity.marketo_nurture_new_track_id,
        prep_marketo_activity.marketo_email_name,
        prep_marketo_activity.marketo_email_id,
        prep_marketo_activity.marketo_campaign_run_id,
        prep_marketo_activity.marketo_email_category,
        prep_marketo_activity.marketo_email_bounce_reason,
        prep_marketo_activity.marketo_email_subcategory,
        prep_marketo_activity.marketo_email_program_step_id,
        prep_marketo_activity.marketo_email_test_variant,
        prep_marketo_activity.changed_score_field,
        prep_marketo_activity.scoring_rule,
        prep_marketo_activity.old_score,
        prep_marketo_activity.new_score,
        prep_marketo_activity.clicked_url,
        prep_marketo_activity.push_lead_to_marketo_source,
        prep_marketo_activity.push_lead_to_marketo_source_id,
        prep_marketo_activity.marketo_score_decay_reason,
        prep_marketo_activity.marketo_score_decay_type,
        COALESCE(trial_self_managed_default.trial_type,trial_saas_default.trial_type,trial_self_managed_business.trial_type,trial_saas_business.trial_type,prep_marketo_activity.trial_type) AS trial_type,
        COALESCE(trial_self_managed_default.activity_type,trial_saas_default.activity_type,trial_self_managed_business.activity_type,trial_saas_business.activity_type,prep_marketo_activity.activity_type) AS activity_type,
        COALESCE(trial_self_managed_default.in_current_scoring_model,trial_saas_default.in_current_scoring_model,trial_self_managed_business.in_current_scoring_model,trial_saas_business.in_current_scoring_model,prep_marketo_activity.in_current_scoring_model) AS in_current_scoring_model,
        COALESCE(trial_self_managed_default.scored_action,trial_saas_default.scored_action,trial_self_managed_business.scored_action,trial_saas_business.scored_action,prep_marketo_activity.scored_action) AS scored_action,
        sheetload_marketo_lead_scores_source.current_score,
        sheetload_marketo_lead_scores_source.previous_score,
        sheetload_marketo_lead_scores_source.test_score
    FROM prep_marketo_activity
    LEFT JOIN trial_self_managed_default
        ON prep_marketo_activity.dim_marketo_person_id=trial_self_managed_default.dim_marketo_person_id
            AND prep_marketo_activity.marketo_activity_sk = trial_self_managed_default.marketo_activity_sk
    LEFT JOIN trial_saas_default
        ON prep_marketo_activity.dim_marketo_person_id=trial_saas_default.dim_marketo_person_id
            AND prep_marketo_activity.marketo_activity_sk = trial_saas_default.marketo_activity_sk
    LEFT JOIN trial_self_managed_business
        ON prep_marketo_activity.dim_marketo_person_id=trial_self_managed_business.dim_marketo_person_id
            AND prep_marketo_activity.marketo_activity_sk = trial_self_managed_business.marketo_activity_sk
    LEFT JOIN trial_saas_business
        ON prep_marketo_activity.dim_marketo_person_id = trial_saas_business.dim_marketo_person_id
            AND prep_marketo_activity.marketo_activity_sk = trial_saas_business.marketo_activity_sk
    LEFT JOIN sheetload_marketo_lead_scores_source
        ON prep_marketo_activity.activity_type=sheetload_marketo_lead_scores_source.activity_type
            AND (prep_marketo_activity.scored_action=sheetload_marketo_lead_scores_source.scored_action
            OR sheetload_marketo_lead_scores_source.scored_action IS NULL)

)

SELECT *
FROM final