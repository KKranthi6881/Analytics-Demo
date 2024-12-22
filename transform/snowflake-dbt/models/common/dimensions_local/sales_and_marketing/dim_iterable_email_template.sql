{{ simple_cte([
    ('prep_iterable_email_template','prep_iterable_email_template')
]) }}

SELECT
-- Ids
  dim_iterable_template_sk,

  -- Dimensions
  iterable_email_template_from_email,
  iterable_email_template_from_name,
  iterable_email_template_google_analytics_campaign_name,
  iterable_email_template_html,
  iterable_email_template_plain_text,
  iterable_email_template_preheader_text,
  iterable_email_template_reply_to_email,
  iterable_email_template_subject,
  iterable_email_template_locale,
  iterable_email_template_cache_data_feed,
  is_iterable_email_template_default_locale,
  iterable_email_template_merge_data_feed_context,
  iterable_template_name,
  iterable_template_type,
  iterable_email_link_param_key
FROM prep_iterable_email_template
