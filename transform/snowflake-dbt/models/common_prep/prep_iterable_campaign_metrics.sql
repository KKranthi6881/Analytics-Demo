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
        campaign_app_uninstalls_total AS iterable_campaign_app_uninstalls_total,
        campaign_complaints_total AS iterable_campaign_complaints_total,
        campaign_email_bounced_total AS iterable_campaign_email_bounced_total,
        campaign_email_clicked_total AS iterable_campaign_email_clicked_total,
        campaign_email_opened_total AS iterable_campaign_email_opened_total,
        campaign_email_delivered_total AS iterable_campaign_email_delivered_total,
        campaign_email_sends_total AS iterable_campaign_email_sends_total,
        campaign_hosted_unsubscribe_clicks_total AS iterable_campaign_hosted_unsubscribe_clicks_total,
        campaign_purchases_total AS iterable_campaign_purchases_total,
        campaign_pushes_bounced_total AS iterable_campaign_pushes_bounced_total,
        campaign_pushes_opened_total AS iterable_campaign_pushes_opened_total,
        campaign_pushes_sent_total AS iterable_campaign_pushes_sent_total,
        campaign_unsubscribes_total AS iterable_campaign_unsubscribes_total,
        campaign_email_bounced_unique AS iterable_campaign_email_bounced_unique,
        campaign_email_clicks_unique AS iterable_campaign_email_clicks_unique,
        campaign_email_opens_or_clicks_unique AS iterable_campaign_email_opens_or_clicks_unique,
        campaign_hosted_unsubscribe_clicks_unique AS iterable_campaign_hosted_unsubscribe_clicks_unique,
        campaign_purchases_unique AS iterable_campaign_purchases_unique,
        campaign_pushes_bounced_unique AS iterable_campaign_pushes_bounced_unique,
        campaign_pushes_opened_unique AS iterable_campaign_pushes_opened_unique,
        campaign_pushes_sent_unique AS iterable_campaign_pushes_sent_unique,
        campaign_unsubscribes_unique AS iterable_campaign_unsubscribes_unique,
        campaign_email_opens_filtered_unique AS iterable_campaign_email_opens_filtered_unique,
        campaign_purchases_email_m AS iterable_campaign_purchases_email_m,
        campaign_custom_conversions_sum AS iterable_campaign_custom_conversions_sum,
        campaign_emails_delivered_unique AS iterable_campaign_emails_delivered_unique,
        campaign_custom_conversions_unique AS iterable_campaign_custom_conversions_unique,
        campaign_email_opens_filtered_total AS iterable_campaign_email_opens_filtered_total,
        campaign_email_opens_unique AS iterable_campaign_email_opens_unique,
        campaign_custom_conversions_total AS iterable_campaign_custom_conversions_total,
        campaign_email_holdouts_total AS iterable_campaign_email_holdouts_total,
        campaign_custom_conversion_value_average AS iterable_campaign_custom_conversion_value_average,
        campaign_email_send_skips_total AS iterable_campaign_email_send_skips_total,
        campaign_email_sends_unique AS iterable_campaign_email_sends_unique,
        campaign_revenue_m_email AS iterable_campaign_revenue_m_email,
        SUM(campaign_email_delivered_total/NULLIF(campaign_email_sends_total,0)) AS iterable_campaign_delivery_rate,
        SUM(campaign_email_clicked_total/NULLIF(campaign_email_sends_total,0)) AS iterable_campaign_click_rate,
        SUM(campaign_email_clicks_unique/NULLIF(campaign_email_sends_unique,0)) AS iterable_campaign_unique_click_rate,
        SUM(campaign_email_clicked_total/NULLIF(campaign_email_opened_total,0)) AS iterable_campaign_click_to_open_rate,
        SUM(campaign_email_clicks_unique/NULLIF(campaign_email_opens_unique,0)) AS iterable_campaign_unique_click_to_open_rate,
        SUM(campaign_unsubscribes_total/NULLIF(campaign_email_sends_total,0)) AS iterable_campaign_unsubscribe_rate,
        SUM(campaign_unsubscribes_unique/NULLIF(campaign_email_sends_unique,0)) AS iterable_campaign_unique_unsubscribe_rate
    FROM iterable_campaign_metrics_source
    {{dbt_utils.group_by(n=42)}}

)

{{ dbt_audit(
    cte_ref="final",
    created_by="@rkohnke",
    updated_by="@rkohnke",
    created_date="2024-09-23",
    updated_date="2024-09-24"
) }}