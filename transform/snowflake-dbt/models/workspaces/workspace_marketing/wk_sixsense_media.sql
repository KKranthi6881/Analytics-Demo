{{ simple_cte([
  ('sixsense_media_source', 'sixsense_media_source')
]) }}

SELECT
  -- CRM account identifiers
  crm_account_id,
  crm_account_name,
  crm_account_country,
  crm_account_domain,
  
  -- SixSense identifiers
  sixsense_media_mid_id,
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
  date_day

FROM sixsense_media_source