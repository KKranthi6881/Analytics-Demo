{{ simple_cte([
    ('prep_iterable_email_template','prep_iterable_email_template')
]) }}

SELECT
-- Ids
    dim_iterable_template_sk,
    iterable_email_template_id,
    iterable_email_template_campaign_id,
    iterable_email_template_data_feed_id,
    iterable_email_template_data_feed_ids_array,
    iterable_template_message_type_id,
    iterable_template_client_id,
    iterable_template_creator_user_id,
    iterable_email_template_updated_at_id,
    iterable_email_template_updated_date_id,
    iterable_template_created_at_id,
    iterable_template_created_date_id,
    iterable_email_link_param_updated_at_id,
    iterable_email_link_param_updated_date_id,
    {{ get_date_id('iterable_template_updated_at_last') }} AS iterable_template_updated_at_last_id,

-- Dates
    iterable_email_template_updated_at,
    iterable_email_template_updated_date,
    iterable_template_created_at,
    iterable_template_created_date,
    iterable_email_link_param_updated_at,
    iterable_email_link_param_updated_date,
    iterable_template_updated_at_last
FROM prep_iterable_email_template