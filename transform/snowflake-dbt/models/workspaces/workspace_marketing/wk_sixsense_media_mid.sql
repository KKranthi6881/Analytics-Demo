{{ simple_cte([
    ('sixsense_media_mid_source', 'sixsense_media_mid_source')
]) }}

SELECT 
    -- SixSense identifiers
    sixsense_mid,
    sixsense_account_name,
    sixsense_account_country,
    sixsense_account_domain,
    
    -- Campaign information
    sixsense_campaign_name,
    sixsense_campaign_id,
    ad_group,
    ad_name,
    ad_id,
    
    -- Performance metrics
    impressions,
    clicks,
    newly_engaged,
    increased_engagement,
    spend,
    
    -- Date and metadata
    date_day,
    _fivetran_synced

FROM sixsense_media_mid_source