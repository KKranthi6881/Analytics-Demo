{{ simple_cte([
    ('iterable_campaign_metrics_source', 'iterable_campaign_metrics_source')
]) }}

, final AS (

    SELECT
        campaign_id AS iterable_campaign_id,
        campaign_date AS iterable_campaign_date,
        is_campaign_deleted AS is_iterable_campaign_deleted,
        campaign_average_order_value AS iterable_campaign_average_order_value,
        campaign_purchases AS iterable_campaign_purchases,
        campaign_revenue AS iterable_campaign_revenue,
        campaign_revenue_m AS iterable_campaign_revenue_m,
        campaign_total_app_uninstalls AS iterable_campaign_app_uninstalls_total,
        campaign_total_complaints AS iterable_campaign_complaints_total,
        campaign_total_email_bounced AS iterable_campaign_email_bounced_total,
        campaign_total_email_clicked AS iterable_campaign_email_clicked_total,
        campaign_total_email_delivered AS iterable_campaign_email_delivered_total,
        campaign_total_email_sends AS iterable_campaign_email_sends_total,
        campaign_total_hosted_unsubscribe_clicks AS iterable_campaign_hosted_unsubscribe_clicks_total,
        campaign_total_purchases AS iterable_campaign_purchases_total,
        campaign_total_pushes_bounced AS iterable_campaign_pushes_bounced_total,
        campaign_total_pushes_opened AS iterable_campaign_pushes_opened_total,
        campaign_total_pushes_sent AS iterable_campaign_pushes_sent_total,
        campaign_total_unsubscribes AS iterable_campaign_unsubscribes_total,
        campaign_unique_email_bounced AS iterable_campaign_email_bounced_unique,
        campaign_unique_email_clicks AS iterable_campaign_email_clicks_unique,
        campaign_unique_email_opens_or_clicks AS iterable_campaign_email_opens_or_clicks_unique,
        campaign_unique_hosted_unsubscribe_clicks AS iterable_campaign_hosted_unsubscribe_clicks_unique,
        campaign_unique_purchases AS iterable_campaign_purchases_unique,
        campaign_unique_pushes_bounced AS iterable_campaign_pushes_bounced_unique,
        campaign_unique_pushes_opened AS iterable_campaign_pushes_opened_unique,
        campaign_unique_pushes_sent AS iterable_campaign_pushes_sent_unique,
        campaign_unique_unsubscribes AS iterable_campaign_unsubscribes_unique,
        campaign_unique_email_opens_filtered_ AS iterable_campaign_email_opens_filtered_unique,
        campaign_purchases_m_email_ AS iterable_campaign_purchases_email_m,
        campaign_sum_of_custom_conversions AS iterable_campaign_custom_conversions_sum,
        campaign_unique_emails_delivered AS iterable_campaign_emails_delivered_unique,
        campaign_unique_custom_conversions AS iterable_campaign_custom_conversions_unique,
        campaign_total_email_opens_filtered_ AS iterable_campaign_email_opens_filtered_total,
        campaign_unique_email_opens AS iterable_campaign_email_opens_unique,
        campaign_total_custom_conversions AS iterable_campaign_custom_conversions_total,
        campaign_total_email_holdout AS iterable_campaign_email_holdouts_total,
        campaign_average_custom_conversion_value AS iterable_campaign_custom_conversion_value_average,
        campaign_total_email_send_skips AS iterable_campaign_email_send_skips_total,
        campaign_unique_email_sends AS iterable_campaign_email_sends_unique,
        campaign_revenue_m_email_ AS iterable_campaign_revenue_m_email,
        SUM(campaign_total_email_delivered/NULLIF(campaign_total_email_sends,0)) AS iterable_campaign_delivery_rate,
        SUM(campaign_total_email_clicked/NULLIF(campaign_total_email_sends,0)) AS iterable_campaign_click_rate,
        SUM(campaign_unique_email_clicks/NULLIF(campaign_unique_email_sends,0)) AS iterable_campaign_unique_click_rate,
        SUM(campaign_total_email_clicked/NULLIF(campaign_total_email_opens,0)) AS iterable_campaign_click_to_open_rate,
        SUM(campaign_unique_email_clicks/NULLIF(campaign_unique_email_opens,0)) AS iterable_campaign_unique_click_to_open_rate,
        SUM(campaign_total_unsubscribes/NULLIF(campaign_total_email_sends,0)) AS iterable_campaign_unsubscribe_rate,
        SUM(campaign_unique_unsubscribes/NULLIF(campaign_unique_email_sends,0)) AS iterable_campaign_unique_unsubscribe_rate
    FROM iterable_campaign_metrics_source
    {{dbt_utils.group_by(n=41)}}

)

{{ dbt_audit(
    cte_ref="final",
    created_by="@rkohnke",
    updated_by="@rkohnke",
    created_date="2024-09-23",
    updated_date="2024-09-23"
) }}