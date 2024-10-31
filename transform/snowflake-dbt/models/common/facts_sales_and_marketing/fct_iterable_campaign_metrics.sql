SELECT 

-- Ids
    iterable_campaign_metric_sk,
    iterable_campaign_id,

-- Date
    iterable_campaign_date,

-- Totals
    iterable_campaign_app_uninstalls_total,
    iterable_campaign_complaints_total,
    iterable_campaign_email_bounced_total,
    iterable_campaign_email_clicked_total,
    iterable_campaign_email_opened_total,
    iterable_campaign_email_delivered_total,
    iterable_campaign_email_sends_total,
    iterable_campaign_hosted_unsubscribe_clicks_total,
    iterable_campaign_purchases_total,
    iterable_campaign_pushes_bounced_total,
    iterable_campaign_pushes_opened_total,
    iterable_campaign_pushes_sent_total,
    iterable_campaign_unsubscribes_total,
    iterable_campaign_email_opens_filtered_total,
    iterable_campaign_custom_conversions_total,
    iterable_campaign_email_holdouts_total,
    iterable_campaign_email_send_skips_total
    
-- Unique Counts
    iterable_campaign_email_bounced_unique,
    iterable_campaign_email_clicks_unique,
    iterable_campaign_email_opens_unique,
    iterable_campaign_hosted_unsubscribe_clicks_unique,
    iterable_campaign_purchases_unique,
    iterable_campaign_pushes_bounced_unique,
    iterable_campaign_pushes_opened_unique,
    iterable_campaign_pushes_sent_unique,
    iterable_campaign_unsubscribes_unique,
    iterable_campaign_email_opens_filtered_unique,
    iterable_campaign_emails_delivered_unique,
    iterable_campaign_custom_conversions_unique,
    iterable_campaign_email_sends_unique,
    
-- Other Values
    iterable_campaign_custom_conversion_value_average,
    iterable_campaign_purchases_email_m,
    iterable_campaign_custom_conversions_sum,
    iterable_campaign_revenue_m_email,
    iterable_campaign_delivery_rate,
    iterable_campaign_average_order_value,
    iterable_campaign_purchases,
    iterable_campaign_revenue,
    iterable_campaign_revenue_m,

-- Calculated Rates
    iterable_campaign_click_rate,
    iterable_campaign_unique_click_rate,
    iterable_campaign_click_to_open_rate,
    iterable_campaign_unique_click_to_open_rate,
    iterable_campaign_unsubscribe_rate,
    iterable_campaign_unique_unsubscribe_rate
FROM {{ ref('prep_iterable_campaign_metrics')}}
